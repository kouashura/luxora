import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/services/routing_service.dart';
import '../../../../design_system/components/animations/luxora_list_animation.dart';
import '../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../design_system/components/media/luxora_map.dart';
import '../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/spacing/luxora_radii.dart';
import '../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../design_system/layouts/luxora_scaffold.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../providers/booking_provider.dart';
import '../providers/booking_price_provider.dart';
import '../providers/destination_provider.dart';
import '../widgets/booking_progress.dart';
import '../widgets/vehicle_showcase_card.dart';

final _routingServiceProvider = Provider<RoutingService>((ref) {
  return RoutingService();
});

class VehicleSelectionPage extends ConsumerStatefulWidget {
  const VehicleSelectionPage({super.key});

  @override
  ConsumerState<VehicleSelectionPage> createState() =>
      _VehicleSelectionPageState();
}

class _VehicleSelectionPageState
    extends ConsumerState<VehicleSelectionPage> {
  final _mapController = MapController();

  RouteResult? _route;
  bool _isLoadingRoute = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchRoute());
  }

  /// Récupère l'itinéraire réel via Valhalla.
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
          via: [for (final s in ref.read(selectedStopsProvider)) s.latLng],
        );

    if (!mounted) return;

    setState(() {
      _route = route;
      _isLoadingRoute = false;
    });
    _fitAll();
  }

  /// Cadre la carte sur tout le trajet (départ, arrêts, destination).
  void _fitAll() {
    final dest = ref.read(selectedDestinationProvider);
    if (dest == null) return;
    final pts = <LatLng>[
      ...(_route?.points ?? const <LatLng>[]),
      ref.read(selectedPickupProvider),
      for (final s in ref.read(selectedStopsProvider)) s.latLng,
      dest.latLng,
    ];
    if (pts.length < 2) return;
    try {
      _mapController.fitCamera(CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(pts),
        padding: const EdgeInsets.fromLTRB(40, 40, 40, 60),
      ));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vehicles = ref.watch(vehicleClassesProvider);
    final bookingState = ref.watch(bookingProvider);
    final pickup = ref.watch(selectedPickupProvider);
    final destination = ref.watch(selectedDestinationProvider);

    // Centre la carte
    final center = destination != null
        ? _midpoint(pickup, destination.latLng)
        : pickup;

    // Points de la polyline : route réelle OU ligne droite en fallback
    final routePoints = _route?.points ??
        (destination != null
            ? [
                pickup,
                for (final s in ref.watch(selectedStopsProvider)) s.latLng,
                destination.latLng,
              ]
            : <LatLng>[]);

    return LuxoraScaffold(
        scrollable: false,
      applyPadding: false,
      appBar: LuxoraAppBar(
        forceBackButton: true,
        overline: l10n.homeBookingOverline,
        title: l10n.bookingVehicle,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ─── Carte avec itinéraire ─────────────────────
          SizedBox(
            height: 220,
            child: Stack(
              children: [
                LuxoraMap(
                  mapController: _mapController,
                  center: center,
                  initialZoom: 13,
                  markers: [
                    Marker(
                      point: pickup,
                      width: 36,
                      height: 36,
                      child: const LuxoraMapMarker(
                        icon: Icons.my_location_rounded,
                        isPrimary: false,
                        size: 36,
                      ),
                    ),
                    for (final (i, s)
                        in ref.watch(selectedStopsProvider).indexed)
                      Marker(
                        point: s.latLng,
                        width: 26,
                        height: 26,
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: LuxoraColors.obsidian,
                            border: Border.all(
                                color: LuxoraColors.champagne, width: 2),
                          ),
                          child: Text(
                            '${i + 1}',
                            style: LuxoraTextStyles.caption.copyWith(
                              color: LuxoraColors.champagne,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                    if (destination != null)
                      Marker(
                        point: destination.latLng,
                        width: 44,
                        height: 44,
                        child: const LuxoraMapMarker(
                          icon: Icons.location_on_rounded,
                        ),
                      ),
                  ],
                  polylines: routePoints.length >= 2
                      ? [
                          Polyline(
                            points: routePoints,
                            color: LuxoraColors.champagne,
                            strokeWidth: 4,
                            borderColor: LuxoraColors.obsidian,
                            borderStrokeWidth: 1.5,
                          ),
                        ]
                      : [],
                ),

                Positioned(
                  top: 12,
                  left: 12,
                  child: Material(
                    color: LuxoraColors.obsidian.withOpacity(0.9),
                    shape: const CircleBorder(
                      side: BorderSide(color: LuxoraColors.dividerGold, width: 0.5),
                    ),
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Actualiser',
                      onPressed: _isLoadingRoute ? null : _fetchRoute,
                      icon: const Icon(Icons.refresh_rounded,
                          size: 18, color: LuxoraColors.champagne),
                    ),
                  ),
                ),
                // ─── Loading route ─────────────────────────
                if (_isLoadingRoute)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: LuxoraColors.obsidian.withOpacity(0.9),
                        borderRadius: LuxoraRadii.brPill,
                        border: Border.all(
                          color: LuxoraColors.dividerGold,
                          width: 0.5,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.5,
                              color: LuxoraColors.champagne,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Calcul de l\'itinéraire…',
                            style: LuxoraTextStyles.caption.copyWith(
                              color: LuxoraColors.textPrimary,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // ─── Info trajet ──────────────────────────
                if (_route != null && destination != null)
                  Positioned(
                    left: 16,
                    bottom: 16,
                    right: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: LuxoraColors.obsidian.withOpacity(0.9),
                        borderRadius: LuxoraRadii.brPill,
                        border: Border.all(
                          color: LuxoraColors.dividerGold,
                          width: 0.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.route_rounded,
                            size: 14,
                            color: LuxoraColors.champagne,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${_route!.distanceText} · ${_route!.durationText}',
                              style: LuxoraTextStyles.caption.copyWith(
                                color: LuxoraColors.textPrimary,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // ─── Contenu ───────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                const BookingProgress(currentStep: 2),
                const SizedBox(height: 24),

                Text(
                  'Choisissez votre\ncompagnon de route.',
                  style: LuxoraTextStyles.displayMedium
                      .copyWith(fontSize: 24),
                ),
              ],
            ),
          ),

          const SizedBox(height: LuxoraSpacing.md),

          Expanded(
            child: ListView.separated(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 24),
              itemCount: vehicles.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: LuxoraSpacing.md),
              itemBuilder: (context, index) {
                final vehicle = vehicles[index];
                final selected =
                    bookingState.selectedVehicleId == vehicle.id;

                return LuxoraListAnimation(
                  index: index,
                  child: VehicleShowcaseCard(
                    vehicle: vehicle,
                    selected: selected,
                    estimateLabel:
                        priceLabel(ref, vehicle.id),
                    onTap: () => ref
                        .read(bookingProvider.notifier)
                        .selectVehicle(vehicle.id),
                  ),
                );
              },
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(24),
            child: LuxoraPrimaryButton(
              label: l10n.bookingContinue,
              icon: Icons.arrow_forward_rounded,
              onPressed: bookingState.selectedVehicleId == null
                  ? null
                  : () => context.push(RouteNames.chauffeurPreferences),
            ),
          ),
        ],
      ),
    );
  }

  LatLng _midpoint(LatLng a, LatLng b) {
    return LatLng(
      (a.latitude + b.latitude) / 2,
      (a.longitude + b.longitude) / 2,
    );
  }
}
