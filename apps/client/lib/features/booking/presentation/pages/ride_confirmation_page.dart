import '../widgets/client_contact.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../design_system/components/surfaces/luxora_card.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../design_system/layouts/luxora_scaffold.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../providers/booking_provider.dart';
import '../../../../core/services/pricing_service.dart';
import '../providers/booking_price_provider.dart';
import '../providers/destination_provider.dart';
import 'package:latlong2/latlong.dart';
import '../widgets/price_detail_card.dart';
import '../widgets/booking_progress.dart';
import '../widgets/price_elegant_row.dart';
import '../providers/tolls_provider.dart';

class RideConfirmationPage extends ConsumerStatefulWidget {
  const RideConfirmationPage({super.key});

  @override
  ConsumerState<RideConfirmationPage> createState() =>
      _RideConfirmationPageState();
}

class _RideConfirmationPageState
    extends ConsumerState<RideConfirmationPage> {
  bool _isSubmitting = false;

  /// Distance estimée à vol d'oiseau (+30 % de détour) quand l'itinéraire échoue.
  double _fallbackKm(LatLng from, LatLng? to) {
    if (to == null) return 0;
    final pts = [
      from,
      for (final s in ref.read(selectedStopsProvider)) s.latLng,
      to,
    ];
    var m = 0.0;
    for (var i = 1; i < pts.length; i++) {
      m += const Distance().as(LengthUnit.Meter, pts[i - 1], pts[i]);
    }
    return m / 1000 * 1.3;
  }

  PriceBreakdown? _fallbackQuote(String vehicleId, LatLng from, LatLng? to) {
    if (to == null) return null;
    final km = _fallbackKm(from, to);
    return ref.read(pricingServiceProvider).quote(
          distanceKm: km,
          durationMin: km / 25 * 60,
          vehicleId: vehicleId,
        );
  }

  Future<void> _confirm() async {
    final bookingState = ref.read(bookingProvider);
    final vehicles = ref.read(vehicleClassesProvider);
    final vehicle = vehicles.firstWhere(
      (v) => v.id == bookingState.selectedVehicleId,
      orElse: () => vehicles.first,
    );

    final quote = ref.read(bookingQuoteProvider(vehicle.id)) ??
        _fallbackQuote(
          vehicle.id,
          ref.read(selectedPickupProvider),
          ref.read(selectedDestinationProvider)?.latLng,
        );
    if (quote == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Prix indisponible : choisissez une destination.')),
      );
      return;
    }
    final offer = ref.read(bookingOfferProvider);
    final estimatedPrice = ref
        .read(pricingServiceProvider)
        .clampOffer(offer ?? quote.total, quote.total)
        .toDouble();

    if (!await ensureClientContact(context)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Votre numéro est requis pour commander.')),
        );
      }
      return;
    }
    if (!mounted) return;

    final dest = ref.read(selectedDestinationProvider)?.latLng;
    final tolls = dest == null
        ? null
        : ref.read(tollsProvider(
            tollKeyOf(ref.read(selectedPickupProvider), dest, vehicle.id)));
    if (tolls != null && tolls.isLoading) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vérification des péages, un instant…')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final bookingId = await ref
        .read(bookingProvider.notifier)
        .submitBooking(
          estimatedPrice: estimatedPrice,
          estimatedDuration: Duration(
            minutes: ((ref.read(bookingRouteProvider).valueOrNull?.durationSeconds ??
                            1080) /
                        60)
                    .round() +
                vehicle.eta,
          ),
          vehicleId: vehicle.id,
          extraFields: {
            'quotedPrice': quote.total,
            'offerPercent':
                ((estimatedPrice / quote.total - 1) * 100).round(),
            ...ref.read(pricingServiceProvider).rulesSnapshot(),
            'quotedTollTotal': tolls?.valueOrNull?.total ?? 0,
          },
        );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (bookingId != null) {
      // Succès : naviguer vers le tracking
      context.push(RouteNames.rideTracking);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Erreur lors de la création de la réservation.'),
          backgroundColor: LuxoraColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bookingState = ref.watch(bookingProvider);
    final vehicles = ref.watch(vehicleClassesProvider);
    final vehicle = vehicles.firstWhere(
      (v) => v.id == bookingState.selectedVehicleId,
      orElse: () => vehicles.first,
    );

    final pickNow = ref.watch(selectedPickupProvider);
    final destNow = ref.watch(selectedDestinationProvider)?.latLng;
    final realQuote = ref.watch(bookingQuoteProvider(vehicle.id));
    final quote = realQuote ?? _fallbackQuote(vehicle.id, pickNow, destNow);
    final approximate = realQuote == null && quote != null;
    final route = ref.watch(bookingRouteProvider).valueOrNull;
    final km = route == null
        ? _fallbackKm(pickNow, destNow)
        : route.distanceMeters / 1000;
    final rideMin = route == null ? 18 : (route.durationSeconds / 60).round();
    final offer = ref.watch(bookingOfferProvider);
    final estimatedPrice = quote == null
        ? 0.0
        : ref
            .watch(pricingServiceProvider)
            .clampOffer(offer ?? quote.total, quote.total)
            .toDouble();
    final estimatedDuration = Duration(minutes: rideMin + vehicle.eta);

    final tolls = destNow == null
        ? null
        : ref.watch(tollsProvider(tollKeyOf(pickNow, destNow, vehicle.id)));
    final tollList = tolls?.valueOrNull?.tolls ?? const <Toll>[];
    final tollTotal = tolls?.valueOrNull?.total ?? 0;
    final tollNotice = tolls == null
        ? null
        : tolls.when(
            loading: () => 'Vérification des péages…',
            error: (_, __) =>
                'Péages non vérifiés : tout péage franchi sera ajouté au prix.',
            data: (q) => q.total == 0
                ? null
                : 'Ce trajet passe par un péage : ${PricingService.format(q.total)} ajoutés au prix, seulement s’il est franchi.',
          );

    return LuxoraScaffold(
        scrollable: false,
      appBar: LuxoraAppBar(
        forceBackButton: true,
        overline: l10n.homeBookingOverline,
        title: l10n.bookingConfirmation,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          const BookingProgress(currentStep: 4),
          const SizedBox(height: 32),

          Text(
            'Votre voyage.',
            style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 26),
          ),

          const SizedBox(height: LuxoraSpacing.xl),

          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ─── Itinéraire ─────────────────────────
                  LuxoraCard(
                    goldBorder: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ItineraryRow(
                          icon: Icons.my_location_outlined,
                          label: 'Départ',
                          value: bookingState.pickup,
                        ),
                        if (ref.watch(passengerProvider) != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 32, top: 4),
                            child: Text(
                              'Pour ${ref.watch(passengerProvider)!.name} · ${ref.watch(passengerProvider)!.phone}',
                              style: LuxoraTextStyles.caption.copyWith(
                                  fontSize: 11, color: LuxoraColors.champagne),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(left: 10),
                          child: Container(
                            width: 0.5,
                            height: 18,
                            color: LuxoraColors.dividerGold,
                          ),
                        ),
                        for (final (i, s)
                            in ref.watch(selectedStopsProvider).indexed) ...[
                          _ItineraryRow(
                            icon: Icons.flag_outlined,
                            label: 'Arrêt ${i + 1}',
                            value: s.label,
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 10),
                            child: Container(
                              width: 0.5,
                              height: 18,
                              color: LuxoraColors.dividerGold,
                            ),
                          ),
                        ],
                        _ItineraryRow(
                          icon: Icons.location_on_outlined,
                          label: 'Destination',
                          value: bookingState.destination ?? '—',
                          isGold: true,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: LuxoraSpacing.md),

                  LuxoraCard(
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: LuxoraColors.graphite,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            vehicle.icon,
                            color: LuxoraColors.champagne,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                vehicle.name,
                                style: LuxoraTextStyles.titleMedium
                                    .copyWith(fontSize: 17),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${vehicle.tagline} · ETA ${vehicle.eta} min',
                                style: LuxoraTextStyles.bodySmall
                                    .copyWith(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: LuxoraSpacing.md),

                  LuxoraCard(
                    child: Column(
                      children: [
                        PriceElegantRow(
                          label: 'Prise en charge',
                          value: PricingService.format((quote?.base ?? 0) * (quote?.classMultiplier ?? 1)),
                        ),
                        const Divider(
                          color: LuxoraColors.divider,
                          height: 1,
                        ),
                        PriceElegantRow(
                          label: 'Distance estimée (${km.toStringAsFixed(1)} km)',
                          value:
                              PricingService.format((quote?.distance ?? 0) * (quote?.classMultiplier ?? 1)),
                        ),
                        const Divider(
                          color: LuxoraColors.divider,
                          height: 1,
                        ),
                        for (final t in tollList) ...[
                          PriceElegantRow(
                            label: t.label,
                            value: '+ ${PricingService.format(t.price)}',
                          ),
                          const Divider(color: LuxoraColors.divider, height: 1),
                        ],
                        PriceElegantRow(
                          label: 'Total estimé',
                          value: quote == null ? '...' : PricingService.format(estimatedPrice + tollTotal),
                          isTotal: true,
                          isGold: true,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: LuxoraSpacing.md),

                  if (tollNotice != null) ...[
                    LuxoraCard(
                      goldBorder: true,
                      child: Text(tollNotice, style: LuxoraTextStyles.bodySmall),
                    ),
                    const SizedBox(height: LuxoraSpacing.md),
                  ],

                  if (ref.watch(selectedStopsProvider).isNotEmpty) ...[
                    LuxoraCard(
                      child: Text(
                        'Prix calculé sur le trajet complet, arrêts compris, dans l\'ordre choisi. '
                        '3 minutes d\'attente gratuites à chaque arrêt, ensuite l\'attente est facturée.',
                        style: LuxoraTextStyles.bodySmall,
                      ),
                    ),
                    const SizedBox(height: LuxoraSpacing.md),
                  ],
                  PriceDetailCard(vehicleId: vehicle.id),

                  const SizedBox(height: LuxoraSpacing.md),

                  Center(
                    child: Text(
                      'Durée estimée · ${estimatedDuration.inMinutes} min${approximate ? ' · prix approximatif' : ''}',
                      style: LuxoraTextStyles.caption,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: LuxoraSpacing.lg),

          LuxoraPrimaryButton(
            label: l10n.bookingConfirm,
            icon: Icons.check_rounded,
            isLoading: _isSubmitting,
            onPressed: _confirm,
          ),

          const SizedBox(height: LuxoraSpacing.lg),
        ],
      ),
    );
  }
}

class _ItineraryRow extends StatelessWidget {
  const _ItineraryRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isGold = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool isGold;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 18,
          color:
              isGold ? LuxoraColors.champagne : LuxoraColors.textSecondary,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: LuxoraTextStyles.caption.copyWith(fontSize: 9),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: LuxoraTextStyles.bodyLarge.copyWith(fontSize: 14),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
