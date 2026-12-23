import '../widgets/ride_contact.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart' as fa;
import 'package:cloud_firestore/cloud_firestore.dart' as fs;
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/services/alert_service.dart';
import '../../../../core/services/local_notification_service.dart';
import '../../../../core/services/pricing_service.dart';
import '../../../../core/services/routing_service.dart';
import '../../../../design_system/components/buttons/luxora_ghost_button.dart';
import '../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../design_system/components/media/luxora_avatar.dart';
import '../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../design_system/components/surfaces/luxora_card.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/spacing/luxora_radii.dart';
import '../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../design_system/layouts/luxora_scaffold.dart';
import '../../data/services/booking_actions_provider.dart';
import '../../data/services/ride_share_service.dart';
import '../providers/booking_provider.dart';
import '../providers/destination_provider.dart';
import '../providers/tracking_provider.dart';
import '../widgets/ride_timeline.dart';
import '../widgets/pause_banner.dart';
import '../widgets/driver_info_card.dart';
import '../widgets/ride_route_map.dart';
import '../widgets/ride_stops_card.dart';
import '../widgets/ride_pin_card.dart';
import '../widgets/nearby_places_sheet.dart';

final _alertServiceProvider = Provider<AlertService>((ref) {
  final service = AlertService();
  ref.onDispose(service.dispose);
  return service;
});

final _routingServiceProvider = Provider<RoutingService>((ref) {
  return RoutingService();
});

final _clientRouteProvider = FutureProvider.autoDispose
    .family<RouteResult?, (double, double, double, double, String)>((ref, k) {
  return ref.watch(_routingServiceProvider).getRoute(
        origin: LatLng(k.$1, k.$2),
        destination: LatLng(k.$3, k.$4),
        via: [
          for (final p in k.$5.split('|').where((e) => e.isNotEmpty))
            LatLng(double.parse(p.split(',')[0]), double.parse(p.split(',')[1])),
        ],
      );
});

/// Tarif attente (FCFA/min) après les 3 minutes gratuites.
const int _kWaitingRate = 500;

/// Minutes gratuites avant facturation.
const int _kFreeWaitingMinutes = 3;

const _retryApi = String.fromEnvironment('OTP_API_URL');

class RideTrackingPage extends ConsumerStatefulWidget {
  const RideTrackingPage({super.key});

  @override
  ConsumerState<RideTrackingPage> createState() => _RideTrackingPageState();
}

class _RideTrackingPageState extends ConsumerState<RideTrackingPage> {

  RouteResult? _route;
  bool _isWaiting = false;
  List<LatLng> _lastRoute = const [];
  List<String> _lastCongestion = const [];

  // Itinéraire stable : origine figée, recalcul seulement si l'objectif change,
  // si le chauffeur sort du tracé (> 80 m) ou toutes les 3 minutes (trafic).
  LatLng? _routeOrigin;
  DateTime _originAt = DateTime.fromMillisecondsSinceEpoch(0);
  String _goalKey = '';
  int _progressIdx = 0;

  /// Projette [p] sur le tracé : (index du segment, point projeté, distance en m).
  (int, LatLng, double) _snapOn(List<LatLng> pts, LatLng p, int from, int to) {
    final kx = math.cos(p.latitude * math.pi / 180) * 111320.0;
    const ky = 110540.0;
    var best = (from, p, double.infinity);
    for (var i = math.max(0, from); i <= to && i + 1 < pts.length; i++) {
      final a = pts[i], b = pts[i + 1];
      final ax = (a.longitude - p.longitude) * kx, ay = (a.latitude - p.latitude) * ky;
      final dx = (b.longitude - a.longitude) * kx, dy = (b.latitude - a.latitude) * ky;
      final len2 = dx * dx + dy * dy;
      final t = len2 == 0 ? 0.0 : (-(ax * dx + ay * dy) / len2).clamp(0.0, 1.0);
      final px = ax + t * dx, py = ay + t * dy;
      final d = math.sqrt(px * px + py * py);
      if (d < best.$3) {
        best = (
          i,
          LatLng(a.latitude + (b.latitude - a.latitude) * t,
              a.longitude + (b.longitude - a.longitude) * t),
          d,
        );
      }
    }
    return best;
  }

  /// Avance sur le tracé en cherchant d'abord vers l'avant (routes aller-retour).
  (int, LatLng, double)? _progressOf(LatLng p) {
    final r = _lastRoute;
    if (r.length < 2) return null;
    var s = _snapOn(r, p, _progressIdx - 3, math.min(r.length - 2, _progressIdx + 400));
    if (s.$3 > 60) s = _snapOn(r, p, 0, r.length - 2);
    return s.$3.isFinite ? s : null;
  }

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final bookingState = ref.watch(bookingProvider);

    // ── Écoute statuts + notifications + sonnerie ──
    ref.listen<AsyncValue<BookingTrackingState?>>(
      currentBookingTrackingProvider,
      (prev, next) {
        final prevStatus = prev?.valueOrNull?.status;
        final nextStatus = next.valueOrNull?.status;
        if (prevStatus == nextStatus) return;

        if (nextStatus == 'pending' &&
            (prevStatus == 'accepted' ||
                prevStatus == 'driver_arriving' ||
                prevStatus == 'arrived' ||
                prevStatus == 'waiting')) {
          if (mounted) setState(() => _isWaiting = false);
          LocalNotificationService.instance.showSilent(
            id: 6,
            title: 'Nouveau chauffeur en cours',
            body: "Votre chauffeur n'est plus disponible. Nous en cherchons un autre.",
          );
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  "Votre chauffeur n'est plus disponible. Nous recherchons un autre chauffeur.",
                ),
              ),
            );
          }
        }
        if (nextStatus == 'accepted') _notifyAccepted();
        if (nextStatus == 'driver_arriving') _notifyDriverArriving();
        if (nextStatus == 'arrived') _notifyArrived(ref);

        if (nextStatus == 'cancelled' && context.mounted) {
          _onCancelled();
          return;
        }

        if (nextStatus == 'completed' && context.mounted) {
          context.push(RouteNames.bookingCompleted);
        }
      },
    );

    final tracking = ref.watch(currentBookingTrackingProvider).valueOrNull;
    final status = tracking?.status ?? 'pending';

    final vehicles = ref.watch(vehicleClassesProvider);
    final vehicle = vehicles.firstWhere(
      (v) => v.id == bookingState.selectedVehicleId,
      orElse: () => vehicles.first,
    );

    final pickup = ref.watch(selectedPickupProvider);
    final destination = ref.watch(selectedDestinationProvider);
    final driverPos = tracking?.driverPosition;

    final started = status == 'in_progress';
    final beforePickup = status == 'accepted' ||
        status == 'driver_arriving' ||
        status == 'arrived' ||
        status == 'waiting';
    final LatLng? liveOrigin = (started || beforePickup) ? driverPos : pickup;
    final LatLng? target = beforePickup ? pickup : destination?.latLng;
    final allStops = tracking?.stops ?? const <Map<String, dynamic>>[];
    // Arrêts pas encore faits : affichés sur la carte.
    final pendingStops = [
      for (final s in allStops)
        if (s['status'] != 'done' && s['lat'] is num && s['lng'] is num)
          LatLng((s['lat'] as num).toDouble(), (s['lng'] as num).toDouble()),
    ];
    // Le tracé ne repasse jamais par un arrêt où le chauffeur est déjà arrivé.
    final routeStops = beforePickup
        ? const <LatLng>[]
        : [
            for (final s in allStops)
              if (s['status'] != 'done' &&
                  s['arrivedAt'] == null &&
                  s['lat'] is num &&
                  s['lng'] is num)
                LatLng((s['lat'] as num).toDouble(), (s['lng'] as num).toDouble()),
          ];
    final viaKey = routeStops
        .map((p) => '${p.latitude.toStringAsFixed(5)},${p.longitude.toStringAsFixed(5)}')
        .join('|');
    final goalKey = target == null
        ? ''
        : '${target.latitude.toStringAsFixed(5)},${target.longitude.toStringAsFixed(5)}#$viaKey';
    if (goalKey != _goalKey) {
      _goalKey = goalKey;
      _routeOrigin = null;
      _lastRoute = const [];
      _lastCongestion = const [];
      _progressIdx = 0;
    }
    final prog = (liveOrigin != null && (started || beforePickup))
        ? _progressOf(liveOrigin)
        : null;
    if (liveOrigin != null &&
        (_routeOrigin == null ||
            (prog != null && prog.$3 > 80) ||
            (prog == null && _lastRoute.length >= 2) ||
            DateTime.now().difference(_originAt).inMinutes >= 3)) {
      _routeOrigin = liveOrigin;
      _originAt = DateTime.now();
    }
    final origin = _routeOrigin;
    final routeAsync = (origin == null || target == null)
        ? null
        : ref.watch(_clientRouteProvider((
            double.parse(origin.latitude.toStringAsFixed(5)),
            double.parse(origin.longitude.toStringAsFixed(5)),
            double.parse(target.latitude.toStringAsFixed(5)),
            double.parse(target.longitude.toStringAsFixed(5)),
            viaKey,
          )));
    final liveRoute = routeAsync?.valueOrNull ?? _route;
    final freshPts = routeAsync?.valueOrNull?.points;
    if (freshPts != null && freshPts.isNotEmpty && !identical(freshPts, _lastRoute)) {
      _lastRoute = freshPts;
      _lastCongestion = routeAsync?.valueOrNull?.congestion ?? const [];
      _progressIdx = 0;
    }
    // En attendant Mapbox (ou s'il ne répond pas) : tracé direct dans le bon ordre.
    final shownRoute = _lastRoute.isNotEmpty
        ? _lastRoute
        : [
            if (liveOrigin != null) liveOrigin,
            ...routeStops,
            if (target != null) target,
          ];
    final shownProg = _lastRoute.isNotEmpty && (started || beforePickup) && driverPos != null
        ? _progressOf(driverPos)
        : null;
    if (shownProg != null && shownProg.$3 <= 60) _progressIdx = shownProg.$1;


    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      appBar: const LuxoraAppBar(
        forceBackButton: false,
        overline: 'En cours',
        title: 'Votre chauffeur',
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: Stack(
              children: [
                RideRouteMap(
                  route: shownRoute,
                  congestion: _lastRoute.isEmpty ? const [] : _lastCongestion,
                  progressIndex:
                      shownProg != null && shownProg.$3 <= 60 ? shownProg.$1 : 0,
                  progressPoint:
                      shownProg != null && shownProg.$3 <= 60 ? shownProg.$2 : null,
                  markers: [
                    RouteMarker(pickup),
                    for (final p in pendingStops) RouteMarker(p),
                    if (destination != null)
                      RouteMarker(destination.latLng, filled: true),
                  ],
                  driverPosition: driverPos,
                  showDriverMarker: true,
                  followDriver: started,
                  bottomPadding: 60,
                  topPadding: 120,
                  onRefresh: () async {
                    setState(() => _routeOrigin = null);
                    ref.invalidate(_clientRouteProvider);
                    await Future<void>.delayed(
                        const Duration(milliseconds: 1200));
                  },
                ),
                Positioned(
                  top: 16,
                  left: 16,
                  right: 72,
                  child: _StatusBanner(
                    status: status,
                    route: liveRoute,
                    isLoading: routeAsync?.isLoading ?? false,
                  ),
                ),
                Positioned(
                  bottom: 44,
                  left: 16,
                  child: Material(
                    color: const Color(0xFFD64545),
                    shape: const StadiumBorder(),
                    elevation: 6,
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () => context.push(RouteNames.sos),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.sos, color: Colors.white, size: 20),
                            SizedBox(width: 6),
                            Text(
                              'SOS',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _titleFor(status),
                    style:
                        LuxoraTextStyles.displayMedium.copyWith(fontSize: 24),
                  ),
                  const SizedBox(height: LuxoraSpacing.lg),

                  // ─── Carte chauffeur premium ───────────────
                  DriverInfoCard(
                    name: tracking?.driverName,
                    rating: tracking?.driverRating,
                    vehicle: tracking?.vehicleLabel,
                    plate: tracking?.driverPlate,
                  ),

                  if (tracking?.driverName != null &&
                      const [
                        'accepted',
                        'driver_arriving',
                        'arrived',
                        'waiting',
                        'in_progress',
                      ].contains(status) &&
                      ref.read(bookingProvider).bookingId != null) ...[
                    const SizedBox(height: LuxoraSpacing.md),
                    RideContactBar(
                      bookingId: ref.read(bookingProvider).bookingId!,
                      role: 'client',
                      otherName: tracking?.driverName,
                      otherPhone: tracking?.driverPhone,
                    ),
                  ],

                  if (tracking?.bookingId != null &&
                      const ['accepted', 'driver_arriving', 'arrived', 'waiting']
                          .contains(status)) ...[
                    const SizedBox(height: LuxoraSpacing.md),
                    RidePinCard(bookingId: tracking!.bookingId!),
                  ],

                  // ─── Chrono d'attente ────────────────
                  if (status == 'waiting' || status == 'arrived') ...[
                    const SizedBox(height: LuxoraSpacing.lg),
                    _WaitingTimer(
                      startedAt: tracking?.waitingStartedAt,
                    ),
                  ],

                  const SizedBox(height: LuxoraSpacing.lg),

                  if (status == 'in_progress' && tracking?.pausedAt != null) ...[
                    PauseBanner(
                      since: tracking!.pausedAt!,
                      previousSeconds: tracking!.pauseSeconds,
                    ),
                    const SizedBox(height: LuxoraSpacing.lg),
                  ],

                  // ─── Timeline ────────────────────────
                  Text(
                    'PROGRESSION',
                    style: LuxoraTextStyles.overline.copyWith(
                      fontSize: 10,
                      color: LuxoraColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  RideTimeline(
                    steps: [
                      RideTimelineStep(
                        label: 'Réservation confirmée',
                        subtitle: 'Votre demande est acceptée',
                        done: status != 'pending',
                        active: status == 'pending',
                      ),
                      RideTimelineStep(
                        label: 'Chauffeur en route',
                        subtitle:
                            status == 'accepted' || status == 'driver_arriving'
                                ? 'Il arrive bientôt'
                                : 'Chauffeur en route',
                        done: status == 'arrived' ||
                            status == 'waiting' ||
                            status == 'in_progress' ||
                            status == 'completed',
                        active:
                            status == 'accepted' || status == 'driver_arriving',
                      ),
                      RideTimelineStep(
                        label: 'Prise en charge',
                        subtitle: status == 'arrived' || status == 'waiting'
                            ? 'Votre chauffeur est là'
                            : 'Rendez-vous au point de départ',
                        done: status == 'in_progress' || status == 'completed',
                        active: status == 'arrived' || status == 'waiting',
                      ),
                      RideTimelineStep(
                        label: 'Destination',
                        subtitle: destination?.label ?? 'Non spécifiée',
                        done: status == 'completed',
                        active: status == 'in_progress',
                      ),
                    ],
                  ),

                  const SizedBox(height: LuxoraSpacing.lg),

                  // ─── Actions ─────────────────────────
                  if (status == 'accepted' ||
                      status == 'driver_arriving' ||
                      status == 'arrived' ||
                      status == 'waiting')
                    LuxoraGhostButton(
                      label: 'Contacter le chauffeur',
                      icon: Icons.chat_bubble_outline,
                      onPressed: () => context.push(RouteNames.conciergeChat),
                    ),

                  // Bouton OK "je suis là"
                  if (status == 'arrived' && !_isWaiting) ...[
                    _OnShow(onShow: _showArrivedDialog),
                    const SizedBox(height: 12),
                    LuxoraPrimaryButton(
                      label: 'OK, j’arrive',
                      icon: Icons.check_circle_rounded,
                      onPressed: _handleWaitingClick,
                    ),
                  ],

                  // Indicateur "Attente en cours"
                  if (status == 'waiting' || _isWaiting) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: LuxoraColors.success.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: LuxoraColors.success.withOpacity(0.3),
                          width: 0.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.timer_outlined,
                            size: 18,
                            color: LuxoraColors.success,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Attente en cours',
                              style: LuxoraTextStyles.bodySmall.copyWith(
                                color: LuxoraColors.success,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (tracking?.bookingId != null &&
                      const [
                        'accepted',
                        'driver_arriving',
                        'arrived',
                        'waiting',
                        'in_progress',
                      ].contains(status))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => showNearbyPlaces(
                          context,
                          bookingId: tracking!.bookingId!,
                          origin: driverPos ?? pickup,
                          stops: tracking.stops,
                          canAddStop: true,
                        ),
                        icon: const Icon(Icons.explore_outlined,
                            size: 18, color: LuxoraColors.champagne),
                        label: Text(
                          'À proximité : restaurant, station, pharmacie…',
                          style: LuxoraTextStyles.bodySmall.copyWith(
                              color: LuxoraColors.champagne, fontSize: 12),
                        ),
                      ),
                    ),
                  if (tracking?.bookingId != null)
                    RideStopsCard(
                      bookingId: tracking!.bookingId!,
                      status: status,
                      stops: tracking.stops,
                    ),

                  if (status == 'pending' ||
                      status == 'accepted' ||
                      status == 'driver_arriving' ||
                      status == 'arrived' ||
                      status == 'waiting') ...[
                    const SizedBox(height: 12),
                    LuxoraGhostButton(
                      label: 'Annuler la course',
                      icon: Icons.close_rounded,
                      onPressed: () => _confirmCancel(context, ref),
                    ),
                  ],

                  if (status == 'completed') ...[
                    const SizedBox(height: 12),
                    LuxoraPrimaryButton(
                      label: 'Voir le détail',
                      icon: Icons.receipt_long_rounded,
                      onPressed: () =>
                          context.push(RouteNames.bookingCompleted),
                    ),
                  ],

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _noDriverOpen = false;

  /// Course annulée : message « aucun chauffeur » avec relance, sinon retour à l'accueil.
  Future<void> _onCancelled() async {
    final id = ref.read(bookingProvider).bookingId;
    String? reason;
    if (id != null) {
      try {
        final snap = await fs.FirebaseFirestore.instance
            .collection('bookings')
            .doc(id)
            .get();
        reason = snap.data()?['cancelReason'] as String?;
      } catch (_) {}
    }
    if (!mounted) return;
    if (id == null || reason != 'no_driver') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La course a été annulée.')),
      );
      ref.read(bookingProvider.notifier).reset();
      context.go(RouteNames.home);
      return;
    }
    if (_noDriverOpen) return;
    _noDriverOpen = true;
    final retry = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.local_taxi_outlined, size: 40),
        title: const Text('Aucun chauffeur disponible'),
        content: const Text(
          'Tous nos chauffeurs sont occupés ou trop loin pour le moment. '
          'Vous pouvez relancer la recherche maintenant ou réessayer dans quelques minutes.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Réessayer'),
          ),
        ],
      ),
    );
    _noDriverOpen = false;
    if (!mounted) return;
    if (retry == true && await _retrySearch(id)) return;
    if (!mounted) return;
    ref.read(bookingProvider.notifier).reset();
    context.go(RouteNames.home);
  }

  Future<bool> _retrySearch(String id) async {
    try {
      final token = await fa.FirebaseAuth.instance.currentUser?.getIdToken();
      if (token != null) {
        final r = await http
            .post(
              Uri.parse('$_retryApi/rides/retry'),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({'bookingId': id}),
            )
            .timeout(const Duration(seconds: 15));
        if (r.statusCode == 200) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Nouvelle recherche lancée.')),
            );
          }
          return true;
        }
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Impossible de relancer la recherche. Réessayez depuis l'accueil."),
        ),
      );
    }
    return false;
  }

  Future<void> _handleWaitingClick() async {
    final bookingId = ref.read(bookingProvider).bookingId;
    if (bookingId == null) return;

    await ref.read(_alertServiceProvider).stop();

    try {
      await ref.read(bookingActionsServiceProvider).startWaiting(bookingId);
      if (mounted) setState(() => _isWaiting = true);
    } catch (e) {
      debugPrint('handleWaitingClick error: $e');
    }
  }

  void _notifyAccepted() {
    LocalNotificationService.instance.showSilent(
      id: 1,
      title: 'Chauffeur en route',
      body: 'Votre chauffeur arrive bientôt.',
    );
  }

  void _notifyDriverArriving() {
    LocalNotificationService.instance.showSilent(
      id: 2,
      title: 'Votre chauffeur arrive',
      body: 'Il sera là dans quelques instants.',
    );
  }

  void _notifyArrived(WidgetRef ref) {
    LocalNotificationService.instance.showWithSound(
      id: 3,
      title: 'Votre chauffeur est là',
      body: 'Confirmez votre présence dans l\'app.',
    );
    ref.read(_alertServiceProvider).playArrivalAlert();
    _showArrivedDialog();
  }

  bool _arrivedDialogOpen = false;

  Future<void> _showArrivedDialog() async {
    if (!mounted || _arrivedDialogOpen || _isWaiting) return;
    _arrivedDialogOpen = true;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.directions_car_filled_rounded, size: 40),
        title: const Text('Votre chauffeur est là'),
        content: const Text('Il vous attend au point de prise en charge. Donnez-lui votre code de départ en montant.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Plus tard'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('OK, j’arrive'),
          ),
        ],
      ),
    );
    _arrivedDialogOpen = false;
    if (ok == true && mounted) _handleWaitingClick();
  }

  String _titleFor(String status) {
    switch (status) {
      case 'pending':
        return 'Recherche\nd\'un chauffeur.';
      case 'accepted':
        return 'Chauffeur\nen route.';
      case 'driver_arriving':
        return 'Votre chauffeur\narrive.';
      case 'arrived':
        return 'Votre chauffeur\nest là.';
      case 'waiting':
        return 'Vous êtes\nen attente.';
      case 'in_progress':
        return 'Course\nen cours.';
      case 'completed':
        return 'Course\nterminée.';
      case 'cancelled':
        return 'Course\nannulée.';
      default:
        return 'En cours.';
    }
  }

  String _initials(String? name) {
    if (name == null || name.isEmpty) return 'LX';
    final parts = name.split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name[0].toUpperCase();
  }

  Future<void> _confirmCancel(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final bookingId = ref.read(bookingProvider).bookingId;
    final service = ref.read(bookingActionsServiceProvider);
    var fee = 0;
    if (bookingId != null) {
      try {
        fee = await service.previewCancelFee(bookingId);
      } catch (_) {}
    }
    if (!context.mounted) return;

    const reasons = [
      'Changement de plan',
      'Chauffeur trop long',
      'Erreur de réservation',
      'Autre',
    ];
    var reason = reasons.first;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: LuxoraColors.graphite,
          title: const Text('Annuler la course ?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                fee > 0
                    ? "Des frais d'annulation de ${PricingService.format(fee)} "
                        "s'appliquent, car votre chauffeur est déjà engagé."
                    : 'Annulation gratuite.',
              ),
              const SizedBox(height: 12),
              for (final r in reasons)
                RadioListTile<String>(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(r),
                  value: r,
                  groupValue: reason,
                  onChanged: (v) => setLocal(() => reason = v ?? reason),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Non'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Oui, annuler'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;
    if (bookingId != null) {
      try {
        await service.cancelByClient(bookingId, reason, fee);
      } catch (e) {
        debugPrint('cancelByClient error: $e');
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("L'annulation a échoué. Réessayez.")),
          );
        }
        return;
      }
    }
    if (!context.mounted) return;
    ref.read(bookingProvider.notifier).reset();
    context.go(RouteNames.home);
  }
}

// ─── Chrono d'attente en temps réel ──────────────────────
class _WaitingTimer extends StatefulWidget {
  const _WaitingTimer({required this.startedAt});

  final DateTime? startedAt;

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
    final start = widget.startedAt;
    if (start == null) {
      setState(() => _elapsed = Duration.zero);
      return;
    }
    setState(() => _elapsed = DateTime.now().difference(start));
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
              Text(
                'Temps d\'attente',
                style: LuxoraTextStyles.labelLarge.copyWith(
                  fontSize: 13,
                  color: billedMin > 0
                      ? LuxoraColors.error
                      : LuxoraColors.champagne,
                ),
              ),
              const Spacer(),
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

// ─── Marker chauffeur avec halo pulsant ──────────────────
class DriverMarker extends StatefulWidget {
  const DriverMarker({super.key});

  @override
  State<DriverMarker> createState() => _DriverMarkerState();
}

class _DriverMarkerState extends State<DriverMarker>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final scale = 1.0 + _controller.value * 0.5;
        final opacity = 1.0 - _controller.value;

        return Stack(
          alignment: Alignment.center,
          children: [
            Transform.scale(
              scale: scale,
              child: Opacity(
                opacity: opacity * 0.5,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: LuxoraColors.champagne.withOpacity(0.4),
                  ),
                ),
              ),
            ),
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: LuxoraColors.obsidian,
                shape: BoxShape.circle,
                border: Border.all(
                  color: LuxoraColors.champagne,
                  width: 2.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: LuxoraColors.champagne.withOpacity(0.4),
                    blurRadius: 16,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: const Icon(
                Icons.directions_car_filled_rounded,
                size: 24,
                color: LuxoraColors.champagne,
              ),
            ),
          ],
        );
      },
    );
  }
}

// ─── Bannière statut ──────────────────────────────────────
class _StatusBanner extends ConsumerWidget {
  const _StatusBanner({
    required this.status,
    required this.route,
    required this.isLoading,
  });

  final String status;
  final RouteResult? route;
  final bool isLoading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (label, color) = _labelAndColor();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: LuxoraColors.obsidian.withOpacity(0.95),
        borderRadius: LuxoraRadii.brLg,
        border: Border.all(
          color: color.withOpacity(0.3),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.5),
                  blurRadius: 8,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isLoading ? 'Calcul de l\'itinéraire…' : label,
                  style: LuxoraTextStyles.labelMedium.copyWith(
                    color: LuxoraColors.textPrimary,
                    fontSize: 13,
                  ),
                ),
                if (route != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${route!.distanceText} · ${route!.durationText}'
                    '${route!.trafficDelayMinutes >= 3 ? ' · +${route!.trafficDelayMinutes} min de bouchons' : ''}',
                    style: LuxoraTextStyles.caption.copyWith(
                      fontSize: 10,
                      color: LuxoraColors.textTertiary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (isLoading)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 1.5,
                color: LuxoraColors.champagne,
              ),
            ),
          if (const {
            'accepted',
            'driver_arriving',
            'arrived',
            'waiting',
            'in_progress',
          }.contains(status))
            IconButton(
              tooltip: 'Partager ma course',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.share_rounded,
                  size: 20, color: LuxoraColors.champagne),
              onPressed: () {
                final id = ref.read(bookingProvider).bookingId;
                if (id == null) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Course introuvable. Réessayez.')));
                  return;
                }
                shareRide(context, id);
              },
            ),
        ],
      ),
    );
  }

  (String, Color) _labelAndColor() {
    switch (status) {
      case 'pending':
        return ('Recherche d\'un chauffeur…', LuxoraColors.textSecondary);
      case 'accepted':
        return ('Chauffeur en route', LuxoraColors.champagne);
      case 'driver_arriving':
        return ('Votre chauffeur arrive', LuxoraColors.champagne);
      case 'arrived':
        return ('Votre chauffeur est là', LuxoraColors.success);
      case 'waiting':
        return ('Attente en cours', LuxoraColors.champagne);
      case 'in_progress':
        return ('Course en cours', LuxoraColors.champagne);
      case 'completed':
        return ('Course terminée', LuxoraColors.success);
      case 'cancelled':
        return ('Course annulée', LuxoraColors.error);
      default:
        return ('En cours', LuxoraColors.champagne);
    }
  }
}


/// Lance [onShow] une fois, juste apres le premier affichage.
class _OnShow extends StatefulWidget {
  const _OnShow({required this.onShow});
  final VoidCallback onShow;
  @override
  State<_OnShow> createState() => _OnShowState();
}

class _OnShowState extends State<_OnShow> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onShow());
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
