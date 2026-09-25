import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/route_names.dart';
import '../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/booking_provider.dart';
import '../providers/tracking_provider.dart';

class BookingCompletedPage extends ConsumerWidget {
  const BookingCompletedPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingState = ref.watch(bookingProvider);
    final bookingId = bookingState.bookingId;

    final trackingAsync = bookingId != null
        ? ref.watch(bookingTrackingProvider(bookingId))
        : const AsyncValue<BookingTrackingState?>.data(null);
    final tracking = trackingAsync.valueOrNull;

    final finalPrice =
        tracking?.finalPrice ?? tracking?.estimatedPrice ?? 0.0;

    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      appBar: const LuxoraAppBar(
        forceBackButton: false,
        overline: 'TERMINÉE',
        title: 'Course terminée',
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 32),

              // ─── Icône succès ────────────────────────
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: LuxoraColors.champagne.withOpacity(0.1),
                    border: Border.all(
                      color: LuxoraColors.champagne.withOpacity(0.4),
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 48,
                    color: LuxoraColors.champagne,
                  ),
                ),
              ),

              const SizedBox(height: 32),

              Text(
                'Course\nterminée.',
                style: LuxoraTextStyles.displayMedium
                    .copyWith(fontSize: 32),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 12),

              Text(
                'Merci d\'avoir voyagé avec LUXORA.',
                style: LuxoraTextStyles.bodyMedium,
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              // ─── Montant ─────────────────────────────
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: LuxoraColors.graphite,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: LuxoraColors.champagne.withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      'MONTANT TOTAL',
                      style: LuxoraTextStyles.overline.copyWith(
                        fontSize: 9,
                        color: LuxoraColors.textTertiary,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${finalPrice.toStringAsFixed(0)} F',
                      style: LuxoraTextStyles.displayMedium.copyWith(
                        fontSize: 44,
                        color: LuxoraColors.champagne,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Payé en espèces',
                      style: LuxoraTextStyles.bodySmall.copyWith(
                        fontSize: 11,
                        color: LuxoraColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: LuxoraSpacing.lg),

              // ─── Détails ─────────────────────────────
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: LuxoraColors.graphite,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    _DetailRow(
                      label: 'Trajet',
                      value: tracking?.distanceKm != null
                          ? '${tracking!.distanceKm!.toStringAsFixed(1)} km'
                          : '—',
                    ),
                    const Divider(
                      color: LuxoraColors.divider,
                      height: 24,
                    ),
                    _DetailRow(
                      label: 'Durée',
                      value: tracking?.durationMin != null
                          ? '${tracking!.durationMin} min'
                          : '—',
                    ),
                    const Divider(
                      color: LuxoraColors.divider,
                      height: 24,
                    ),
                    _DetailRow(
                      label: 'Date',
                      value: DateFormat('dd MMM yyyy · HH:mm', 'fr').format(
                        tracking?.updatedAt ?? DateTime.now(),
                      ),
                    ),
                    if (tracking?.driverName != null) ...[
                      const Divider(
                        color: LuxoraColors.divider,
                        height: 24,
                      ),
                      _DetailRow(
                        label: 'Chauffeur',
                        value: tracking!.driverName!,
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              // ─── Bouton retour ───────────────────────
              LuxoraPrimaryButton(
                label: 'Retour à l\'accueil',
                icon: Icons.home_rounded,
                onPressed: () {
                  ref.read(bookingProvider.notifier).reset();
                  context.go(RouteNames.home);
                },
              ),

              const SizedBox(height: LuxoraSpacing.xxxl),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: LuxoraTextStyles.bodySmall.copyWith(
            fontSize: 13,
            color: LuxoraColors.textSecondary,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 13),
        ),
      ],
    );
  }
}
