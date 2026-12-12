import 'dart:async';

import 'package:flutter/material.dart';
import '../providers/navigation_controller.dart';
import '../widgets/nav_banner.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../core/services/routing_service.dart';
import '../../../../../core/services/off_route_detector.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../../domain/entities/active_ride.dart';
import '../providers/active_ride_provider.dart';
import '../widgets/active_ride_card.dart';
import '../widgets/ride_route_map.dart';
import '../providers/ride_route_provider.dart';
import '../widgets/ride_actions_bar.dart';
import '../widgets/pause_widgets.dart';
import '../widgets/cancel_widgets.dart';
import '../widgets/confirm_complete.dart';
import '../../../../../core/services/providers/driver_location_providers.dart';
import '../../data/repositories/active_ride_repository.dart';

const int _kWaitingRate = 500;
const int _kFreeWaitingMinutes = 3;

class ActiveRidePage extends ConsumerStatefulWidget {
  const ActiveRidePage({super.key});

  @override
  ConsumerState<ActiveRidePage> createState() => _ActiveRidePageState();
}

class _ActiveRidePageState extends ConsumerState<ActiveRidePage> {
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // ✅ Détecte la fin de course et navigue une seule fois
    ref.listen<AsyncValue<ActiveRide?>>(
      activeRideProvider,
      (prev, next) {
        final prevRide = prev?.valueOrNull;
        final ride = next.valueOrNull;
        // La course disparait de la liste active apres in_progress = terminee
        if (prevRide == null) return;
        if (ride != null && ride.bookingId == prevRide.bookingId) return;
        if (prevRide.status != ActiveRideStatus.inProgress) {
          if (_hasNavigated) return;
          _hasNavigated = true;
          ref.read(driverLocationServiceProvider).stopTracking();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('La course a été annulée.')),
            );
            context.go(RouteNames.driverHome);
          });
          return;
        }
        if (_hasNavigated) return;

        _hasNavigated = true;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          context.push(
              '${RouteNames.rideCompleted}?bookingId=${prevRide.bookingId}');
        });
      },
    );

    final rideAsync = ref.watch(activeRideProvider);

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'COURSE EN COURS',
        title: 'Navigation',
      ),
      body: rideAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(
            color: LuxoraColors.champagne,
          ),
        ),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Erreur : $e',
              style: LuxoraTextStyles.bodyMedium
                  .copyWith(color: LuxoraColors.error),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (rawRide) {
          if (rawRide == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.directions_car_outlined,
                      size: 48,
                      color: LuxoraColors.textTertiary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Aucune course active.',
                      style: LuxoraTextStyles.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          ActiveRide ride = rawRide;
          if (ride.destinationLatLng == null &&
              ride.destinationAddress.isNotEmpty &&
              ride.destinationAddress != 'Destination inconnue') {
            final g = ref
                .watch(geocodeAddressProvider(ride.destinationAddress))
                .valueOrNull;
            if (g != null) ride = ride.withDestination(g);
          }
          debugPrint('DBG-PAGE status=${ride.status} pickup=${ride.pickupLatLng} dest=${ride.destinationLatLng} driver=${ride.driverLatLng}');
          if (ride.pickupLatLng != null) {
            return _MapLayout(ride: ride);
          }

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                ActiveRideCard(ride: ride),

                // ─── Chrono d'attente (si client a confirmé) ───
                if (ride.status == ActiveRideStatus.waiting &&
                    ride.waitingStartedAt != null) ...[
                  const SizedBox(height: LuxoraSpacing.lg),
                  _WaitingTimer(startedAt: ride.waitingStartedAt!),
                ],

                // ─── Client en attente de confirmation ───
                if (ride.status == ActiveRideStatus.arrived) ...[
                  const SizedBox(height: LuxoraSpacing.lg),
                  const _ClientArrivedBanner(),
                ],

                const Spacer(),
                RideActionsBar(ride: ride),
                const SizedBox(height: LuxoraSpacing.lg),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ─── Bannière "client pas encore confirmé" ───────────────
class _ClientArrivedBanner extends StatelessWidget {
  const _ClientArrivedBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: LuxoraColors.champagne.withOpacity(0.4),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.hourglass_empty_rounded,
            size: 20,
            color: LuxoraColors.champagne,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'En attente de la confirmation du client…',
              style: LuxoraTextStyles.bodySmall.copyWith(
                fontSize: 13,
                color: LuxoraColors.champagne,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Chrono d'attente en temps réel ──────────────────────
class _WaitingTimer extends StatefulWidget {
  const _WaitingTimer({required this.startedAt});

  final DateTime startedAt;

  @override
  State<_WaitingTimer> createState() => _WaitingTimerState();
}

class _WaitingTimerState extends State<_WaitingTimer> {
  Timer? _timer;
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tick() {
    if (!mounted) return;
    setState(() {
      _elapsed = DateTime.now().difference(widget.startedAt);
    });
  }

  @override
  Widget build(BuildContext context) {
    final totalMin = _elapsed.inMinutes;
    final billedMin = (totalMin - _kFreeWaitingMinutes).clamp(0, 9999);
    final cost = billedMin * _kWaitingRate;
    final freeRemaining = (_kFreeWaitingMinutes - totalMin).clamp(0, 9999);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: billedMin > 0
              ? LuxoraColors.error.withOpacity(0.4)
              : LuxoraColors.champagne.withOpacity(0.4),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                Icons.timer_outlined,
                size: 20,
                color:
                    billedMin > 0 ? LuxoraColors.error : LuxoraColors.champagne,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Client en attente',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LuxoraTextStyles.labelLarge.copyWith(
                    fontSize: 13,
                    color: billedMin > 0
                        ? LuxoraColors.error
                        : LuxoraColors.champagne,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_elapsed.inMinutes.toString().padLeft(2, '0')}:${(_elapsed.inSeconds % 60).toString().padLeft(2, '0')}',
                style: LuxoraTextStyles.displayMedium.copyWith(
                  fontSize: 22,
                  color: billedMin > 0
                      ? LuxoraColors.error
                      : LuxoraColors.champagne,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (freeRemaining > 0)
            Row(
              children: [
                const Icon(
                  Icons.card_giftcard_rounded,
                  size: 14,
                  color: LuxoraColors.success,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Gratuit : encore $freeRemaining min',
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      fontSize: 12,
                      color: LuxoraColors.success,
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$billedMin min × $_kWaitingRate F/min',
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      fontSize: 12,
                      color: LuxoraColors.textSecondary,
                    ),
                  ),
                ),
                Text(
                  '${cost.toStringAsFixed(0)} F',
                  style: LuxoraTextStyles.labelLarge.copyWith(
                    fontSize: 14,
                    color: LuxoraColors.error,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}


// ─── Disposition avec carte ───────────────────────────────
class _MapLayout extends ConsumerStatefulWidget {
  const _MapLayout({required this.ride});

  final ActiveRide ride;

  @override
  ConsumerState<_MapLayout> createState() => _MapLayoutState();
}

class _MapLayoutState extends ConsumerState<_MapLayout> {
  List<LatLng> _lastRoute = const [];
  List<String> _lastCongestion = const [];
  List<RouteStep> _lastSteps = const [];
  int _stepIdx = 1;
  LatLng? _routeFrom;
  ActiveRideStatus? _statusKey;
  static const _dist = Distance();

  final FlutterTts _tts = FlutterTts();
  bool _voice = true;
  int _spokenStep = -1;
  int _spokenStage = 0;

  final OffRouteDetector _offDetector = OffRouteDetector();
  List<LatLng> _refRoute = const [];
  LatLng? _refTo;
  bool _offRoute = false;
  String _offKey = '';

  Future<void> _speak(String text) async {
    try {
      await _tts.setLanguage('fr-FR');
      await _tts.speak(text);
    } catch (_) {}
  }

  void _maybeSpeak(RouteStep step, double meters) {
    if (_stepIdx != _spokenStep) {
      _spokenStep = _stepIdx;
      _spokenStage = 0;
    }
    final stage = meters <= 60 ? 2 : (meters <= 300 ? 1 : 0);
    if (stage > _spokenStage) {
      _spokenStage = stage;
      final prefix =
          stage == 2 ? '' : 'Dans ${(meters / 10).round() * 10} mètres, ';
      _speak('$prefix${step.instruction}');
    }
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  Future<void> _recalculate(LatLng from, LatLng dest) async {
    setState(() => _offRoute = false);
    final r = await RoutingService().getRoute(origin: from, destination: dest);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (r == null || r.points.length < 2) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Impossible de recalculer. Vérifiez la connexion.')));
      return;
    }
    _refRoute = r.points;
    _refTo = dest;
    _offDetector.reset();
    messenger.showSnackBar(SnackBar(
        content: Text('Nouvel itinéraire : ${r.distanceText} · ${r.durationText}')));
    if (_voice) _speak('Itinéraire recalculé.');
  }

  bool _needsRefresh(LatLng d) {
    final f = _routeFrom;
    if (f == null) return true;
    if (_dist(f, d) > 150) return true;
    if (_lastRoute.length > 1) {
      var min = double.infinity;
      for (final p in _lastRoute) {
        final m = _dist(p, d);
        if (m < min) min = m;
      }
      if (min > 80) return true;
    }
    return false;
  }

  String _fedKey = '';

  @override
  Widget build(BuildContext context) {
    final ride = widget.ride;
    final toPickup = ride.status == ActiveRideStatus.accepted ||
        ride.status == ActiveRideStatus.driverArriving;

    final driverNow = ride.driverLatLng ?? ride.pickupLatLng!;
    if (_routeFrom == null ||
        _statusKey != ride.status ||
        _needsRefresh(driverNow)) {
      _routeFrom = driverNow;
      _statusKey = ride.status;
    }
    final from = _routeFrom!;
    final LatLng? to =
        toPickup ? ride.pickupLatLng : ride.destinationLatLng;

    final nav = to == null ? null : ref.watch(navigationProvider(to));

    // Envoie la position au moteur (hors build, une seule fois par position).
    if (to != null) {
      final pos = ride.driverLatLng ?? driverNow;
      final key = '${to.latitude},${to.longitude},'
          '${pos.latitude},${pos.longitude}';
      if (key != _fedKey) {
        _fedKey = key;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ref.read(navigationProvider(to).notifier).update(pos);
        });
      }
    }

    final fresh = nav?.route?.points;
    if (fresh != null && fresh.isNotEmpty) {
      if (!identical(_lastRoute, fresh)) _stepIdx = 1;
      _lastRoute = fresh;
      _lastCongestion = nav?.route?.congestion ?? const [];
      _lastSteps = nav?.route?.steps ?? const [];
    }

    // ── Détection de mauvais sens (course en cours uniquement) ──
    if (ride.status == ActiveRideStatus.inProgress && to != null) {
      if (fresh != null &&
          fresh.length > 1 &&
          (_refRoute.isEmpty || _refTo != to)) {
        _refRoute = fresh;
        _refTo = to;
        _offDetector.reset();
      }
      final pos = ride.driverLatLng;
      if (pos != null && _refRoute.length > 1) {
        final k = '${pos.latitude},${pos.longitude}';
        if (k != _offKey) {
          _offKey = k;
          final off = _offDetector.update(
              position: pos, route: _refRoute, destination: to);
          if (off && !_offRoute) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              setState(() => _offRoute = true);
              if (_voice) {
                _speak("Vous vous éloignez de l'itinéraire. Faites demi-tour ou recalculez.");
              }
            });
          }
        }
      }
    } else if (_refRoute.isNotEmpty) {
      _refRoute = const [];
      _refTo = null;
      _offRoute = false;
      _offDetector.reset();
    }

    RouteStep? turn;
    double turnMeters = 0;
    if (_lastSteps.length > 1 && ride.driverLatLng != null) {
      final dNow = ride.driverLatLng!;
      if (_stepIdx >= _lastSteps.length) _stepIdx = _lastSteps.length - 1;
      while (_stepIdx < _lastSteps.length - 1 &&
          _dist(_lastSteps[_stepIdx].location, dNow) < 30) {
        _stepIdx++;
      }
      turn = _lastSteps[_stepIdx];
      turnMeters = _dist(turn.location, dNow);
    }
    if (_voice &&
        turn != null &&
        (toPickup || ride.status == ActiveRideStatus.inProgress)) {
      _maybeSpeak(turn, turnMeters);
    }

    final follow = ride.status == ActiveRideStatus.driverArriving ||
        ride.status == ActiveRideStatus.inProgress;

    return Stack(
      children: [
        Positioned.fill(
          child: RideRouteMap(
            route: _lastRoute,
            congestion: _lastCongestion,
            markers: [if (to != null) RouteMarker(to)],
            driverPosition: nav?.snapped ?? ride.driverLatLng,
            progressIndex: nav?.snapIndex ?? 0,
            progressPoint: nav?.snapped,
            followDriver: follow,
            heading: nav?.bearing,
            showDriverMarker: true,
            bottomPadding: ride.status == ActiveRideStatus.inProgress ? 110 : (toPickup ? 170 : 300),
            topPadding: ride.status == ActiveRideStatus.inProgress ? 80 : 190,
          ),
        ),
        if (ride.status == ActiveRideStatus.inProgress && nav != null)
          Positioned(
            top: 12,
            left: 16,
            right: 72,
            child: SafeArea(child: NavBanner(nav: nav)),
          ),
        if (ride.status == ActiveRideStatus.inProgress)
          Positioned(
            top: 104,
            left: 16,
            child: SafeArea(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: LuxoraColors.obsidian.withOpacity(0.92),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: LuxoraColors.champagne.withOpacity(0.5)),
                ),
                child: Text(
                  '${nav?.route != null ? nav!.durationText : '--'}  ·  ${nav?.route != null ? nav!.distanceText : '--'}',
                  style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 14),
                ),
              ),
            ),
          ),
        if (ride.status != ActiveRideStatus.inProgress)
        Positioned(
          top: 12,
          left: 16,
          right: 72,
          child: _RouteInfoCard(
            ride: ride,
            toPickup: toPickup,
            loading: (nav?.loading ?? false) && _lastRoute.isEmpty,
            etaText: nav?.route == null ? null : _etaOf(nav!.remainingSeconds),
            distanceText: (nav?.route != null ? nav!.distanceText : null) ??
                (!toPickup && ride.distanceKm != null
                    ? '${ride.distanceKm!.toStringAsFixed(1)} km'
                    : null),
            durationText: (nav?.route != null ? nav!.durationText : null) ??
                (!toPickup && ride.durationMin != null
                    ? '${ride.durationMin} min'
                    : null),
          ),
        ),
        Positioned(
          top: 200,
          left: 16,
          child: FloatingActionButton.small(
            heroTag: null,
            tooltip: _voice ? 'Couper la voix' : 'Activer la voix',
            backgroundColor: LuxoraColors.obsidian,
            foregroundColor: LuxoraColors.champagne,
            shape: const CircleBorder(
              side: BorderSide(color: LuxoraColors.champagne),
            ),
            onPressed: () {
              setState(() => _voice = !_voice);
              if (!_voice) _tts.stop();
            },
            child: Icon(
                _voice ? Icons.volume_up_rounded : Icons.volume_off_rounded),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (ride.status == ActiveRideStatus.waiting &&
                    ride.waitingStartedAt != null) ...[
                  _WaitingTimer(startedAt: ride.waitingStartedAt!),
                  const SizedBox(height: 8),
                ],
                if (ride.status == ActiveRideStatus.arrived) ...[
                  const _ClientArrivedBanner(),
                  const SizedBox(height: 8),
                ],
                if (toPickup || ride.status == ActiveRideStatus.inProgress) ...[
                  if (ride.status == ActiveRideStatus.inProgress)
                    PauseBanner(bookingId: ride.bookingId),
                  if (_offRoute &&
                      ride.status == ActiveRideStatus.inProgress &&
                      to != null) ...[
                    _OffRouteBanner(
                      onKeep: () {
                        _offDetector.snooze();
                        setState(() => _offRoute = false);
                      },
                      onRecalculate: () => _recalculate(driverNow, to),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (turn != null) ...[
                    _TurnBanner(step: turn, meters: turnMeters),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (to != null) ...[
                        _ExternalNavButton(target: to),
                        const SizedBox(width: 12),
                      ],
                      if (toPickup) ...[
                        CancelRideButton(
                          bookingId: ride.bookingId,
                          compact: true,
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: _FloatingRideAction(ride: ride),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  ActiveRideCard(ride: ride),
                  const SizedBox(height: 12),
                  RideActionsBar(ride: ride),
                  if (ride.status == ActiveRideStatus.arrived ||
                      ride.status == ActiveRideStatus.waiting)
                    CancelRideButton(bookingId: ride.bookingId),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FloatingRideAction extends ConsumerWidget {
  const _FloatingRideAction({required this.ride});

  final ActiveRide ride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(rideFlowProvider).isLoading;
    final st = ride.status;
    final notifier = ref.read(rideFlowProvider.notifier);

    late final String label;
    late final IconData icon;
    late final Future<void> Function() action;
    if (st == ActiveRideStatus.inProgress) {
      label = 'Terminer la course';
      icon = Icons.check_rounded;
      action = () async {
        final early = _earlyEndInfo(ref, ride);
        if (early != null) {
          if (!await _confirmEarlyEnd(context, ride, early)) return;
          ActiveRideRepository.pendingEnd[ride.bookingId] = early;
        } else if (!await confirmCompleteRide(context)) {
          return;
        }
        await notifier.completeRide(ride.bookingId);
      };
    } else if (st == ActiveRideStatus.driverArriving) {
      label = 'Je suis arrivé';
      icon = Icons.location_on_rounded;
      action = () => notifier.updateStatus(
          bookingId: ride.bookingId, status: ActiveRideStatus.arrived);
    } else {
      label = 'Je suis en route';
      icon = Icons.navigation_rounded;
      action = () => notifier.updateStatus(
          bookingId: ride.bookingId,
          status: ActiveRideStatus.driverArriving);
    }

    final mainBtn = FloatingActionButton.extended(
      heroTag: null,
      backgroundColor: LuxoraColors.champagne,
      foregroundColor: LuxoraColors.obsidian,
      icon: loading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(icon),
      label: Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      onPressed: loading ? null : () => action(),
    );
    if (st != ActiveRideStatus.inProgress) return mainBtn;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PauseButton(bookingId: ride.bookingId),
        const SizedBox(width: 10),
        Flexible(child: mainBtn),
      ],
    );
  }
}

class _RouteInfoCard extends StatelessWidget {
  const _RouteInfoCard({
    required this.ride,
    required this.toPickup,
    required this.loading,
    this.distanceText,
    this.durationText,
    this.etaText,
  });

  final ActiveRide ride;
  final bool toPickup;
  final bool loading;
  final String? distanceText;
  final String? durationText;
  final String? etaText;

  Widget _stat(IconData icon, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: LuxoraColors.champagne),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 15),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final target = toPickup ? ride.pickupAddress : ride.destinationAddress;
    final title = toPickup ? 'Vers le client' : 'Vers la destination';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: LuxoraColors.obsidian.withOpacity(0.94),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LuxoraColors.champagne.withOpacity(0.5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: LuxoraTextStyles.bodySmall.copyWith(
              fontSize: 11,
              color: LuxoraColors.champagne,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              _stat(Icons.schedule_rounded,
                  loading ? '...' : (durationText ?? '--')),
              _stat(Icons.straighten_rounded,
                  loading ? '...' : (distanceText ?? '--')),
              if (etaText != null)
                _stat(Icons.flag_rounded, 'Arrivée $etaText'),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            target,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: LuxoraTextStyles.bodySmall.copyWith(
              fontSize: 12,
              color: LuxoraColors.textSecondary,
            ),
          ),
          if (ride.clientName != null) ...[
            const SizedBox(height: 4),
            Text(
              'Client : ${ride.clientName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LuxoraTextStyles.bodySmall.copyWith(fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

class _TurnBanner extends StatelessWidget {
  const _TurnBanner({required this.step, required this.meters});

  final RouteStep step;
  final double meters;

  IconData get _icon {
    if (step.type == 'arrive') return Icons.flag_rounded;
    switch (step.modifier) {
      case 'left':
      case 'sharp left':
      case 'slight left':
        return Icons.turn_left_rounded;
      case 'right':
      case 'sharp right':
      case 'slight right':
        return Icons.turn_right_rounded;
      case 'uturn':
        return Icons.u_turn_left_rounded;
      default:
        return Icons.straight_rounded;
    }
  }

  String get _distText {
    if (meters < 25) return 'Maintenant';
    if (meters < 1000) return 'Dans ${(meters / 10).round() * 10} m';
    return 'Dans ${(meters / 1000).toStringAsFixed(1)} km';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: LuxoraColors.obsidian.withOpacity(0.94),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LuxoraColors.champagne.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          Icon(_icon, size: 32, color: LuxoraColors.champagne),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _distText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 18),
                ),
                Text(
                  step.instruction,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: LuxoraTextStyles.bodySmall.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExternalNavButton extends StatelessWidget {
  const _ExternalNavButton({required this.target});

  final LatLng target;

  Future<void> _open(BuildContext context, bool waze) async {
    final lat = target.latitude;
    final lng = target.longitude;
    final url = waze
        ? 'https://waze.com/ul?ll=$lat,$lng&navigate=yes'
        : 'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving';
    var ok = false;
    try {
      ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Impossible d'ouvrir l'application.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.small(
      heroTag: null,
      backgroundColor: LuxoraColors.obsidian,
      foregroundColor: LuxoraColors.champagne,
      shape: const CircleBorder(
        side: BorderSide(color: LuxoraColors.champagne),
      ),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        backgroundColor: LuxoraColors.graphite,
        builder: (sheet) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.map_rounded,
                  color: LuxoraColors.champagne,
                ),
                title: Text('Google Maps', style: LuxoraTextStyles.bodyMedium),
                onTap: () {
                  Navigator.pop(sheet);
                  _open(context, false);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.navigation_rounded,
                  color: LuxoraColors.champagne,
                ),
                title: Text('Waze', style: LuxoraTextStyles.bodyMedium),
                onTap: () {
                  Navigator.pop(sheet);
                  _open(context, true);
                },
              ),
            ],
          ),
        ),
      ),
      child: const Icon(Icons.open_in_new_rounded),
    );
  }
}


String _etaOf(double seconds) {
  final t = DateTime.now().add(Duration(seconds: seconds.round()));
  return '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';
}


// ─── Fin de course avant la destination ──────────────────
/// null = le chauffeur est arrivé (ou position inconnue) : prix complet.
EarlyEndInfo? _earlyEndInfo(WidgetRef ref, ActiveRide ride) {
  final d = ride.driverLatLng;
  final dest = ride.destinationLatLng;
  if (d == null || dest == null) return null;
  // Distance à vol d'oiseau × 1,2 pour approcher la distance par la route.
  final remaining = const Distance()(d, dest) * 1.2;
  final traveled = ref.read(driverLocationServiceProvider).traveledMeters;
  var plannedKm = ride.distanceKm ?? 0;
  if (plannedKm < 0.2) {
    final pk = ride.pickupLatLng;
    // ignore: unnecessary_null_comparison
    if (pk != null) plannedKm = const Distance()(pk, dest) * 1.2 / 1000;
  }
  final fare = computePartialFare(
    fullPrice: ride.estimatedPrice,
    plannedKm: plannedKm,
    remainingM: remaining,
    traveledM: traveled,
  );
  if (fare == null) return null;
  return EarlyEndInfo(
    remainingMeters: remaining,
    traveledMeters: traveled,
    fare: fare,
    plannedKm: plannedKm,
  );
}

Future<bool> _confirmEarlyEnd(
    BuildContext context, ActiveRide ride, EarlyEndInfo e) async {
  final km = (e.remainingMeters / 1000).toStringAsFixed(1);
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: LuxoraColors.graphite,
      title: Text('Destination non atteinte',
          style: LuxoraTextStyles.labelLarge),
      content: Text(
        'Vous êtes à environ $km km de la destination.\n\n'
        'Le prix sera recalculé selon la distance réellement parcourue : '
        '${e.fare.price.toStringAsFixed(0)} F '
        'au lieu de ${ride.estimatedPrice.toStringAsFixed(0)} F '
        '(hors attente et pauses).',
        style: LuxoraTextStyles.bodyMedium,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Continuer la course'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Terminer ici'),
        ),
      ],
    ),
  );
  return r == true;
}

class _OffRouteBanner extends StatelessWidget {
  const _OffRouteBanner({required this.onKeep, required this.onRecalculate});

  final VoidCallback onKeep;
  final VoidCallback onRecalculate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: LuxoraColors.obsidian.withOpacity(0.96),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LuxoraColors.error.withOpacity(0.8)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: LuxoraColors.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "Vous vous éloignez de l'itinéraire. Faites demi-tour ou recalculez.",
                  style: LuxoraTextStyles.bodySmall.copyWith(fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: onKeep, child: const Text('Garder')),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: onRecalculate,
                child: const Text('Recalculer'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
