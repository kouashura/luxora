import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/earnings_provider.dart';
import '../widgets/earnings_history_tile.dart';
import '../widgets/earnings_summary_card.dart';
import '../widgets/payout_tile.dart';

class DriverEarningsPage extends ConsumerWidget {
  const DriverEarningsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(earningsSummaryProvider);
    final earningsAsync = ref.watch(earningsProvider);
    final methodAsync = ref.watch(payoutMethodProvider);

    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),

              Text(
                'REVENUS',
                style: LuxoraTextStyles.overline.copyWith(
                  fontSize: 10,
                  color: LuxoraColors.textTertiary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Vos gains.',
                style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
              ),
              const SizedBox(height: 8),
              Text(
                'Suivez vos revenus et demandez vos virements.',
                style: LuxoraTextStyles.bodyMedium,
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              EarningsSummaryCard(summary: summary),

              const SizedBox(height: 16),

              LuxoraPrimaryButton(
                label: 'Demander un virement',
                icon: Icons.account_balance_rounded,
                onPressed: summary.balance > 0
                    ? () => context.push('/earnings/payout')
                    : null,
              ),

              const SizedBox(height: 12),

              OutlinedButton.icon(
                onPressed: () =>
                    context.push('/earnings/payout-methods'),
                icon: const Icon(Icons.payment_rounded, size: 16),
                label: Text(
                  methodAsync.maybeWhen(
                    data: (m) => m != null
                        ? '${m.operator.emoji} ${m.operator.label}'
                        : 'Méthode de paiement',
                    orElse: () => 'Méthode de paiement',
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: const BorderSide(color: LuxoraColors.divider),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  foregroundColor: LuxoraColors.textSecondary,
                ),
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              Row(
                children: [
                  Text(
                    'HISTORIQUE',
                    style: LuxoraTextStyles.overline.copyWith(
                      fontSize: 10,
                      color: LuxoraColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => context.push('/earnings/history'),
                    child: Text(
                      'Voir tout',
                      style: LuxoraTextStyles.labelMedium.copyWith(
                        color: LuxoraColors.champagne,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              earningsAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(
                      color: LuxoraColors.champagne,
                    ),
                  ),
                ),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Erreur : $e',
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      color: LuxoraColors.error,
                      fontSize: 12,
                    ),
                  ),
                ),
                data: (earnings) {
                  if (earnings.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.receipt_long_outlined,
                            size: 48,
                            color: LuxoraColors.textTertiary,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Aucun revenu pour le moment.',
                            style: LuxoraTextStyles.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final e in earnings.take(5)) ...[
                        EarningsHistoryTile(earning: e),
                        const SizedBox(height: 8),
                      ],
                    ],
                  );
                },
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              Text(
                'PAYOUTS RÉCENTS',
                style: LuxoraTextStyles.overline.copyWith(
                  fontSize: 10,
                  color: LuxoraColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),

              const _PayoutsSection(),

              const SizedBox(height: LuxoraSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }
}

class _PayoutsSection extends ConsumerWidget {
  const _PayoutsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payoutsAsync = ref.watch(payoutsProvider);

    return payoutsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (payouts) {
        if (payouts.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: Text(
                'Aucun payout pour le moment.',
                style: LuxoraTextStyles.bodySmall.copyWith(
                  color: LuxoraColors.textTertiary,
                  fontSize: 12,
                ),
              ),
            ),
          );
        }
        return Column(
          children: [
            for (final p in payouts.take(5)) ...[
              PayoutTile(payout: p),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }
}
