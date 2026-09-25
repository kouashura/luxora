import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../../domain/entities/active_ride.dart';

class RideCompletedPage extends ConsumerWidget {
  const RideCompletedPage({super.key, required this.ride});

  final ActiveRide ride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Commission par défaut 20% (à synchroniser avec Firestore plus tard)
    const commissionRate = 0.2;
    final gross = ride.estimatedPrice;
    final commission = gross * commissionRate;
    final net = gross - commission;

    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      appBar: const LuxoraAppBar(
        forceBackButton: false,
        overline: 'COURSE TERMINÉE',
        title: 'Fin de course',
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
                    color: LuxoraColors.success.withOpacity(0.1),
                    border: Border.all(
                      color: LuxoraColors.success.withOpacity(0.4),
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 48,
                    color: LuxoraColors.success,
                  ),
                ),
              ),

              const SizedBox(height: 32),

              Text(
                'Course\nterminée.',
                style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 32),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 12),

              Text(
                'Merci pour votre service.',
                style: LuxoraTextStyles.bodyMedium,
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              // ─── Montant net ─────────────────────────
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
                      'VOUS AVEZ GAGNÉ',
                      style: LuxoraTextStyles.overline.copyWith(
                        fontSize: 9,
                        color: LuxoraColors.textTertiary,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${net.toStringAsFixed(0)} F',
                      style: LuxoraTextStyles.displayMedium.copyWith(
                        fontSize: 44,
                        color: LuxoraColors.champagne,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Net après commission',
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
                      label: 'Prix course',
                      value: '${gross.toStringAsFixed(0)} F',
                    ),
                    const Divider(
                      color: LuxoraColors.divider,
                      height: 24,
                    ),
                    _DetailRow(
                      label: 'Commission (20%)',
                      value: '- ${commission.toStringAsFixed(0)} F',
                      valueColor: LuxoraColors.error,
                    ),
                    const Divider(
                      color: LuxoraColors.divider,
                      height: 24,
                    ),
                    _DetailRow(
                      label: 'Distance',
                      value: ride.distanceKm != null
                          ? '${ride.distanceKm!.toStringAsFixed(1)} km'
                          : '—',
                    ),
                    const Divider(
                      color: LuxoraColors.divider,
                      height: 24,
                    ),
                    _DetailRow(
                      label: 'Durée',
                      value: ride.durationMin != null
                          ? '${ride.durationMin} min'
                          : '—',
                    ),
                    const Divider(
                      color: LuxoraColors.divider,
                      height: 24,
                    ),
                    _DetailRow(
                      label: 'Date',
                      value: DateFormat('dd MMM yyyy · HH:mm', 'fr')
                          .format(DateTime.now()),
                    ),
                    if (ride.clientName != null) ...[
                      const Divider(
                        color: LuxoraColors.divider,
                        height: 24,
                      ),
                      _DetailRow(
                        label: 'Client',
                        value: ride.clientName!,
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              // ─── Bouton Fin ──────────────────────────
              LuxoraPrimaryButton(
                label: 'Terminer',
                icon: Icons.check_circle_rounded,
                onPressed: () {
                  context.go(RouteNames.driverHome);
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
  const _DetailRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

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
          style: LuxoraTextStyles.labelLarge.copyWith(
            fontSize: 13,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
