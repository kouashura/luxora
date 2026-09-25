import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/services/alert_service.dart';
import '../../../../core/services/local_notification_service.dart';
import '../../../../core/services/routing_service.dart';
import '../../../../design_system/components/buttons/luxora_ghost_button.dart';
import '../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../design_system/components/media/luxora_avatar.dart';
import '../../../../design_system/components/media/luxora_map.dart';
import '../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../design_system/components/surfaces/luxora_card.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/spacing/luxora_radii.dart';
import '../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../design_system/layouts/luxora_scaffold.dart';
import '../../data/services/booking_actions_provider.dart';
import '../providers/booking_provider.dart';
import '../providers/destination_provider.dart';
import '../providers/tracking_provider.dart';
import '../widgets/ride_timeline.dart';

final _alertServiceProvider = Provider<AlertService>((ref) {
  final service = AlertService();
  ref.onDispose(service.dispose);
  return service;
});

final _routingServiceProvider = Provider<RoutingService>((ref) {
  return RoutingService();
});

/// Tarif attente (FCFA/min) après les 3 minutes gratuites.
const int _kWaitingRate = 500;

/// Minutes gratuites avant facturation.
const int _kFreeWaitingMinutes = 3;

class RideTrackingPage extends ConsumerStatefulWidget {
  const RideTrackingPage({super.key});

  @override
  ConsumerState<RideTrackingPage> createState() => _RideTrackingPageState();
}

class _RideTrackingPageState extends ConsumerState<RideTrackingPage> {
  final _mapController = MapController();

  RouteResult? _route;
  bool _isLoadingRoute = true;
  bool _autoFollow = true;
  bool _isWaiting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchRoute());
  }

  Future<void> _fetchRoute() async {
    final pickup = ref.read(selectedPickupProvider);
    final destination = ref.read(selectedDestinationProvider);

    if (destination == null) {
      setState(() => _isLoadingRoute = false);
      return;
    }

    setState(() => _isLoadingRoute = true);

    final route = await ref.read(_routingServiceProvider).getRoute(
          origin: pickup,
          destination: destination.latLng,
        );

    if (!mounted) return;

    setState(() {
      _route = route;
      _isLoadingRoute = false;
    });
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

        if (nextStatus == 'accepted') _notifyAccepted();
        if (nextStatus == 'driver_arriving') _notifyDriverArriving();
        if (nextStatus == 'arrived') _notifyArrived(ref);

        if (nextStatus == 'cancelled' && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('La course a été annulée par le chauffeur.'),
            ),
          );
          ref.read(bookingProvider.notifier).reset();
          context.go(RouteNames.home);
          return;
        }

        if (nextStatus == 'completed' && context.mounted) {
          context.push(RouteNames.bookingCompleted);
        }
      },
    );

    // ── Auto-follow chauffeur ──
    ref.listen<AsyncValue<BookingTrackingState?>>(
      currentBookingTrackingProvider,
      (prev, next) {
        final newPos = next.valueOrNull?.driverPosition;
        final oldPos = prev?.valueOrNull?.driverPosition;
        if (newPos != null && newPos != oldPos && _autoFollow) {
          _mapController.move(newPos, _mapController.camera.zoom);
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

    final routePoints = _route?.points ??
        (destination != null ? [pickup, destination.latLng] : <LatLng>[]);

    final center = destination != null
        ? LatLng(
            (pickup.latitude + destination.latLng.latitude) / 2,
            (pickup.longitude + destination.latLng.longitude) / 2,
          )
        : pickup;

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
                LuxoraMap(
                  mapController: _mapController,
                  center: center,
                  initialZoom: 13.5,
                  markers: [
                    Marker(
                      point: pickup,
                      width: 32,
                      height: 32,
                      child: Container(
                        decoration: BoxDecoration(
                          color: LuxoraColors.textSecondary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: LuxoraColors.obsidian,
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.trip_origin_rounded,
                          size: 14,
                          color: LuxoraColors.obsidian,
                        ),
                      ),
                    ),
                    if (destination != null)
                      Marker(
                        point: destination.latLng,
                        width: 48,
                        height: 48,
                        child: Container(
                          decoration: BoxDecoration(
                            color: LuxoraColors.champagne,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: LuxoraColors.obsidian,
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: LuxoraColors.champagne.withOpacity(0.5),
                                blurRadius: 20,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.location_on_rounded,
                            size: 24,
                            color: LuxoraColors.obsidian,
                          ),
                        ),
                      ),
                    if (driverPos != null)
                      Marker(
                        point: driverPos,
                        width: 80,
                        height: 80,
                        child: const DriverMarker(),
                      ),
                  ],
                  polylines: routePoints.length >= 2
                      ? [
                          Polyline(
                            points: routePoints,
                            color: Colors.white,
                            strokeWidth: 10,
                          ),
                          Polyline(
                            points: routePoints,
                            color: LuxoraColors.champagneDeep,
                            strokeWidth: 6,
                          ),
                        ]
                      : [],
                ),
                Positioned(
                  top: 16,
                  left: 16,
                  right: 16,
                  child: _StatusBanner(
                    status: status,
                    route: _route,
                    isLoading: _isLoadingRoute,
                  ),
                ),
                Positioned(
                  bottom: 16,
                  right: 16,
                  child: Material(
                    color: LuxoraColors.obsidian.withOpacity(0.9),
                    shape: const CircleBorder(
                      side: BorderSide(
                        color: LuxoraColors.dividerGold,
                        width: 0.5,
                      ),
                    ),
                    child: InkWell(
                      onTap: () {
                        final target = driverPos ?? center;
                        _mapController.move(target, 15);
                        setState(() => _autoFollow = true);
                      },
                      customBorder: const CircleBorder(),
                      child: const Padding(
                        padding: EdgeInsets.all(12),
                        child: Icon(
                          Icons.my_location_rounded,
                          size: 20,
                          color: LuxoraColors.champagne,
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

                  // ─── Carte chauffeur ──────────────────
                  LuxoraCard(
                    goldBorder: true,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        LuxoraAvatar(
                          initials: _initials(tracking?.driverName),
                          size: 56,
                          goldBorder: true,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tracking?.driverName ?? 'Chauffeur',
                                style: LuxoraTextStyles.titleMedium
                                    .copyWith(fontSize: 18),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    size: 14,
                                    color: LuxoraColors.champagne,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    tracking?.driverRating != null
                                        ? '${tracking!.driverRating!.toStringAsFixed(2)} · ${tracking.driverVehicle ?? vehicle.name}'
                                        : vehicle.name,
                                    style: LuxoraTextStyles.bodySmall
                                        .copyWith(fontSize: 12),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ─── Chrono d'attente ────────────────
                  if (status == 'waiting' ||
                      (status == 'arrived' && _isWaiting)) ...[
                    const SizedBox(height: LuxoraSpacing.lg),
                    _WaitingTimer(
                      startedAt: tracking?.waitingStartedAt,
                    ),
                  ],

                  const SizedBox(height: LuxoraSpacing.lg),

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

                  // ─── Véhicule ────────────────────────
                  LuxoraCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: LuxoraColors.graphite,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            vehicle.icon,
                            color: LuxoraColors.champagne,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${vehicle.name} · ${vehicle.tagline}',
                                style: LuxoraTextStyles.labelLarge
                                    .copyWith(fontSize: 13),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Plaque · AB-123-CD',
                                style: LuxoraTextStyles.bodySmall
                                    .copyWith(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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
                    const SizedBox(height: 12),
                    LuxoraPrimaryButton(
                      label: 'OK, je suis là',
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

                  if (status == 'accepted' || status == 'driver_arriving') ...[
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: LuxoraColors.graphite,
        title: const Text('Annuler la course ?'),
        content: const Text(
          'Le chauffeur sera notifié de l\'annulation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Non'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Oui, annuler'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      ref.read(bookingProvider.notifier).reset();
      context.go(RouteNames.home);
    }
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
class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.status,
    required this.route,
    required this.isLoading,
  });

  final String status;
  final RouteResult? route;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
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
                    '${route!.distanceText} · ${route!.durationText}',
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
