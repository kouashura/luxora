import '../widgets/ride_contact.dart';
import '../widgets/chain_offer_banner.dart';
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
import '../widgets/stop_actions.dart';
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
      floatingActionButton: FloatingActionButton.small(
        heroTag: 'sos',
        backgroundColor: Colors.red,
        onPressed: () => context.push(RouteNames.sos),
        child: const Icon(Icons.sos, color: Colors.white),
      ),
      scrollable: false,
      appBar: rideAsync.valueOrNull?.pickupLatLng != null
          ? null
          : const LuxoraAppBar(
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
                ChainOfferListener(ride: ride),
                  ActiveRideCard(ride: ride),
                  const SizedBox(height: 12),
                  RideContactBar(
                    bookingId: ride.bookingId,
                    role: 'driver',
                    otherName: ride.clientName,
                    otherPhone: ride.clientPhone,
                  ),

                // ─── Chrono d'attente (si client a confirmé) ───
                if ((ride.status == ActiveRideStatus.arrived ||
                        ride.status == ActiveRideStatus.waiting) &&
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
  String _spokenKey = '';
  int _spokenStage = 0;

  final OffRouteDetector _offDetector = OffRouteDetector();
  List<LatLng> _refRoute = const [];
  LatLng? _refTo;
  bool _offRoute = false;
  String _offKey = '';
  bool _wasRerouting = false;

  Future<void> _speak(String text) async {
    try {
      await _tts.setLanguage('fr-FR');
      await _tts.speak(text);
    } catch (_) {}
  }

  void _maybeSpeak(RouteStep step, double meters) {
    final key = '${step.type}${step.location.latitude.toStringAsFixed(5)}'
        '${step.location.longitude.toStringAsFixed(5)}';
    if (key != _spokenKey) {
      _spokenKey = key;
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
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final ride = widget.ride;
    final toPickup = ride.status == ActiveRideStatus.accepted ||
        ride.status == ActiveRideStatus.driverArriving;

    final driverNow = ride.driverLatLng ??
        ride.pickupLatLng ??
        const LatLng(5.3599517, -4.0082563);
    if (_routeFrom == null ||
        _statusKey != ride.status ||
        _needsRefresh(driverNow)) {
      _routeFrom = driverNow;
      _statusKey = ride.status;
    }
    final from = _routeFrom!;
    // En course : d'abord le prochain arrêt, puis la destination.
    // En course : prochain arrêt pas encore atteint, puis la destination.
    // Pendant l'attente à un arrêt, le guidage montre déjà la suite (pas de demi-tour).
    final notReached = ride.stops.where((s) => !s.done && s.arrivedAt == null);
    final nextStop = ride.status == ActiveRideStatus.inProgress && notReached.isNotEmpty
        ? notReached.first
        : null;
    final LatLng? to = toPickup
        ? ride.pickupLatLng
        : (nextStop?.latLng ?? ride.destinationLatLng);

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

    // Guidage : une seule source (NavigationNotifier).
    if (_offRoute) _offRoute = false;
    RouteStep? turn;
    double turnMeters = 0;
    if (nav != null && nav.route != null && to != null) {
      if (nav.rerouting || nav.offRoute) {
        turn = RouteStep(
          instruction: "Recalcul de l'itinéraire…",
          distanceMeters: 0,
          location: to,
          type: 'recalc',
          modifier: null,
        );
      } else if (nav.arrived || nav.nearEnd) {
        turn = RouteStep(
          instruction: 'Votre destination est à proximité.',
          distanceMeters: nav.straightMeters,
          location: to,
          type: 'arrive',
          modifier: null,
        );
        turnMeters = nav.straightMeters;
      } else if (nav.nextStep != null) {
        turn = nav.nextStep;
        turnMeters = nav.nextStepMeters;
      }
    }
    if (nav != null) {
      if (nav.rerouting && !_wasRerouting && _voice) {
        _speak("Recalcul de l'itinéraire.");
      }
      _wasRerouting = nav.rerouting;
    }
    if (_voice &&
        turn != null &&
        turn.type != 'recalc' &&
        (toPickup || ride.status == ActiveRideStatus.inProgress)) {
      _maybeSpeak(turn, turnMeters);
    }

    final follow = ride.status == ActiveRideStatus.driverArriving ||
        ride.status == ActiveRideStatus.inProgress;

    final atPickup = ride.status == ActiveRideStatus.arrived ||
        ride.status == ActiveRideStatus.waiting;
    final inTrip = ride.status == ActiveRideStatus.inProgress;
    final routing = toPickup || inTrip;
    final target = (toPickup || atPickup)
        ? ride.pickupAddress
        : (nextStop != null
            ? 'Arrêt ${ride.stops.indexOf(nextStop) + 1} : ${nextStop.label}'
            : ride.destinationAddress);
    final loadingRoute = (nav?.loading ?? false) && _lastRoute.isEmpty;
    final durationText = (nav?.route != null ? nav!.durationText : null) ??
        (!toPickup && ride.durationMin != null ? '${ride.durationMin} min' : null);
    final distanceText = (nav?.route != null ? nav!.distanceText : null) ??
        (!toPickup && ride.distanceKm != null
            ? '${ride.distanceKm!.toStringAsFixed(1)} km'
            : null);
    final etaText =
        nav?.route == null ? null : _etaOf(nav!.remainingSeconds);

    return PopScope(
      canPop: false,
      child: Stack(
      children: [
        Positioned.fill(
          child: RideRouteMap(
            route: _lastRoute,
            congestion: _lastCongestion,
            markers: [
              if (to != null) RouteMarker(to),
              if (nextStop != null)
                for (final s in ride.stops)
                  if (!s.done && s != nextStop) RouteMarker(s.latLng),
              if (nextStop != null && ride.destinationLatLng != null)
                RouteMarker(ride.destinationLatLng!, filled: true),
            ],
            driverPosition: nav?.snapped ?? ride.driverLatLng,
            progressIndex: nav?.snapIndex ?? 0,
            progressPoint: nav?.snapped,
            followDriver: follow,
            heading: nav?.bearing,
            showDriverMarker: true,
            bottomPadding: 170,
            topPadding: 100,
          ),
        ),
        Positioned(
          top: 0,
          left: 12,
          right: 12,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (turn != null && routing)
                    _ManeuverCard(step: turn, meters: turnMeters),
                  if (_offRoute && inTrip && to != null) ...[
                    const SizedBox(height: 8),
                    _OffRouteBanner(
                      onKeep: () {
                        _offDetector.snooze();
                        setState(() => _offRoute = false);
                      },
                      onRecalculate: () => _recalculate(driverNow, to),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: 12,
          top: MediaQuery.of(context).size.height * 0.38,
          child: Column(
            children: [
              _GlassRoundButton(
                icon: _voice
                    ? Icons.volume_up_rounded
                    : Icons.volume_off_rounded,
                onPressed: () {
                  setState(() => _voice = !_voice);
                  if (!_voice) _tts.stop();
                },
              ),
              if (to != null) ...[
                const SizedBox(height: 10),
                _ExternalNavButton(target: to),
              ],
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _sheet(
            context,
            ride,
            toPickup: toPickup,
            atPickup: atPickup,
            inTrip: inTrip,
            routing: routing,
            target: target,
            loadingRoute: loadingRoute,
            durationText: durationText,
            distanceText: distanceText,
            etaText: etaText,
          ),
        ),
      ],
    ));
  }

  Widget _sheet(
    BuildContext context,
    ActiveRide ride, {
    required bool toPickup,
    required bool atPickup,
    required bool inTrip,
    required bool routing,
    required String target,
    required bool loadingRoute,
    String? durationText,
    String? distanceText,
    String? etaText,
  }) {
    final title = toPickup
        ? 'Vers le client'
        : (inTrip
            ? (ride.nextStop != null
                ? 'Vers l\'arrêt ${ride.nextStopIndex + 1} sur ${ride.stops.length}'
                : 'Vers la destination')
            : 'Au départ');
    final subtitle = routing
        ? [distanceText, if (etaText != null) 'Arrivée $etaText']
            .whereType<String>()
            .join('  ·  ')
        : target;
    final cancellable = toPickup || atPickup;
    void toggle() => setState(() => _expanded = !_expanded);

    return GestureDetector(
      onVerticalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v < -150 && !_expanded) setState(() => _expanded = true);
        if (v > 150 && _expanded) setState(() => _expanded = false);
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
        decoration: BoxDecoration(
          color: LuxoraColors.obsidian.withOpacity(0.97),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(
            top: BorderSide(color: LuxoraColors.champagne.withOpacity(0.35)),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.5),
              blurRadius: 24,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: toggle,
                  child: Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      margin: const EdgeInsets.only(top: 2, bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
                if ((ride.status == ActiveRideStatus.arrived ||
                        ride.status == ActiveRideStatus.waiting) &&
                    ride.waitingStartedAt != null) ...[
                  _WaitingTimer(startedAt: ride.waitingStartedAt!),
                  const SizedBox(height: 8),
                ],
                if (inTrip) ...[
                  PauseBanner(bookingId: ride.bookingId),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            routing
                                ? (loadingRoute ? '…' : (durationText ?? '--'))
                                : (ride.clientName ?? 'Client'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LuxoraTextStyles.labelLarge.copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            ride.status == ActiveRideStatus.arrived
                                ? 'En attente du client…'
                                : '$title · $subtitle',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LuxoraTextStyles.bodySmall.copyWith(
                              fontSize: 12.5,
                              color: LuxoraColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!inTrip) ...[
                    _SheetIcon(
                      icon: Icons.chat_bubble_outline_rounded,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => RideChatPage(
                            bookingId: ride.bookingId,
                            role: 'driver',
                            title: ride.clientName ?? 'Client',
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _SheetIcon(
                      icon: Icons.call_outlined,
                      onTap: () => _dial(context, ride.clientPhone),
                    ),
                    const SizedBox(width: 8),
                    ],
                    _SheetIcon(
                      icon: _expanded
                          ? Icons.keyboard_arrow_down_rounded
                          : Icons.keyboard_arrow_up_rounded,
                      onTap: toggle,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (routing)
                  _FloatingRideAction(ride: ride)
                else
                  RideActionsBar(ride: ride),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  alignment: Alignment.topCenter,
                  child: !_expanded
                      ? const SizedBox(width: double.infinity)
                      : ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: MediaQuery.of(context).size.height * 0.4,
                          ),
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const SizedBox(height: 14),
                                Container(height: 1, color: Colors.white12),
                                const SizedBox(height: 12),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.place_outlined,
                                        size: 18,
                                        color: LuxoraColors.champagne),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        target,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: LuxoraTextStyles.bodySmall
                                            .copyWith(fontSize: 13),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                RideContactBar(
                                  bookingId: ride.bookingId,
                                  role: 'driver',
                                  otherName: ride.clientName,
                                  otherPhone: ride.clientPhone,
                                ),
                                if (!routing) ...[
                                  const SizedBox(height: 12),
                                  ActiveRideCard(ride: ride),
                                ],
                                if (cancellable) ...[
                                  const SizedBox(height: 12),
                                  CancelRideButton(bookingId: ride.bookingId),
                                ],
                              ],
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _dial(BuildContext context, String? phone) async {
  final p = (phone ?? '').trim();
  if (p.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Numéro du client indisponible.')),
    );
    return;
  }
  var ok = false;
  try {
    ok = await launchUrl(Uri(scheme: 'tel', path: p));
  } catch (_) {}
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Impossible d'ouvrir le composeur.")),
    );
  }
}

class _GlassRoundButton extends StatelessWidget {
  const _GlassRoundButton({required this.icon, required this.onPressed});
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: LuxoraColors.obsidian.withOpacity(0.93),
      elevation: 4,
      shadowColor: Colors.black,
      shape: CircleBorder(
        side: BorderSide(color: LuxoraColors.champagne.withOpacity(0.45)),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, size: 21, color: LuxoraColors.champagne),
        ),
      ),
    );
  }
}

class _SheetIcon extends StatelessWidget {
  const _SheetIcon({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white10,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, size: 21, color: LuxoraColors.champagne),
        ),
      ),
    );
  }
}

class _ManeuverCard extends StatelessWidget {
  const _ManeuverCard({required this.step, required this.meters});
  final RouteStep step;
  final double meters;

  IconData get _icon {
    if (step.type == 'recalc') return Icons.alt_route_rounded;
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

  String get _dist {
    if (step.type == 'recalc') return 'Recalcul…';
    if (meters < 25) return 'Maintenant';
    if (meters < 1000) return 'Dans ${(meters / 10).round() * 10} m';
    return 'Dans ${(meters / 1000).toStringAsFixed(1)} km';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
      decoration: BoxDecoration(
        color: LuxoraColors.obsidian.withOpacity(0.93),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: LuxoraColors.champagne.withOpacity(0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: LuxoraColors.champagne.withOpacity(0.14),
            ),
            child: Icon(_icon, size: 30, color: LuxoraColors.champagne),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _dist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LuxoraTextStyles.labelLarge.copyWith(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  step.instruction,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: LuxoraTextStyles.bodySmall.copyWith(
                    fontSize: 13,
                    color: LuxoraColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
    final stop = st == ActiveRideStatus.inProgress ? ride.nextStop : null;
    if (stop != null) {
      final n = ride.nextStopIndex + 1;
      if (stop.arrivedAt == null) {
        label = 'Arrivé à l\'arrêt $n';
        icon = Icons.flag_rounded;
        action = () => stopProgress(context, ride.bookingId, 'arrive');
      } else {
        label = 'Repartir de l\'arrêt $n';
        icon = Icons.play_arrow_rounded;
        action = () => stopProgress(context, ride.bookingId, 'leave');
      }
    } else if (st == ActiveRideStatus.inProgress) {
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
      action = () async {
        final from = ride.driverLatLng;
        final to = ride.pickupLatLng;
        if (from != null && to != null) {
          final m = const Distance().as(LengthUnit.Meter, from, to);
          if (m > 200) {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Êtes-vous bien arrivé ?'),
                content: Text(
                    'Vous êtes à ${m.round()} m du point de départ. L’attente du client va être comptée.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('Non')),
                  TextButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('Oui, je suis arrivé')),
                ],
              ),
            );
            if (ok != true) return;
          }
        }
        await notifier.updateStatus(
            bookingId: ride.bookingId, status: ActiveRideStatus.arrived);
      };
    } else {
      label = 'Je suis en route';
      icon = Icons.navigation_rounded;
      action = () => notifier.updateStatus(
          bookingId: ride.bookingId,
          status: ActiveRideStatus.driverArriving);
    }

    final mainBtn = SizedBox(
      height: 54,
      child: ElevatedButton.icon(
        onPressed: loading ? null : () => action(),
        icon: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: LuxoraColors.champagne,
          foregroundColor: LuxoraColors.obsidian,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
    if (st != ActiveRideStatus.inProgress) return mainBtn;
    return Row(
      mainAxisSize: MainAxisSize.max,
      children: [
        ChainOfferListener(ride: ride),
        PauseButton(bookingId: ride.bookingId),
        const SizedBox(width: 10),
        Expanded(child: mainBtn),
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
    if (step.type == 'recalc') return Icons.alt_route_rounded;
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
    if (step.type == 'recalc') return 'Recalcul…';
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
