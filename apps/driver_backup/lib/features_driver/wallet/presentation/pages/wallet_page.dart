import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/wallet_provider.dart';
import '../widgets/wallet_card.dart';
import '../widgets/wallet_transaction_tile.dart';

class WalletPage extends ConsumerWidget {
  const WalletPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walletAsync = ref.watch(walletProvider);
    final txsAsync = ref.watch(walletTransactionsProvider);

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
                'PORTEFEUILLE',
                style: LuxoraTextStyles.overline.copyWith(
                  fontSize: 10,
                  color: LuxoraColors.textTertiary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Mon solde.',
                style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
              ),
              const SizedBox(height: 8),
              Text(
                'Rechargez pour recevoir des courses.',
                style: LuxoraTextStyles.bodyMedium,
              ),

              const SizedBox(height: LuxoraSpacing.lg),

              walletAsync.when(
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
                    style: LuxoraTextStyles.bodySmall
                        .copyWith(color: LuxoraColors.error),
                  ),
                ),
                data: (wallet) {
                  if (wallet == null) {
                    return Center(
                      child: Text(
                        'Portefeuille introuvable.',
                        style: LuxoraTextStyles.bodyMedium,
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      WalletCard(wallet: wallet),

                      const SizedBox(height: 16),

                      ElevatedButton.icon(
                        onPressed: () =>
                            context.push('/wallet/recharge'),
                        icon: const Icon(
                          Icons.add_circle_outline_rounded,
                          size: 18,
                        ),
                        label: const Text('Recharger mon portefeuille'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: LuxoraColors.champagne,
                          foregroundColor: LuxoraColors.obsidian,
                          padding:
                              const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              Text(
                'HISTORIQUE',
                style: LuxoraTextStyles.overline.copyWith(
                  fontSize: 10,
                  color: LuxoraColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),

              txsAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
                data: (txs) {
                  if (txs.isEmpty) {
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
                            'Aucune transaction.',
                            style: LuxoraTextStyles.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final tx in txs) ...[
                        WalletTransactionTile(tx: tx),
                        const SizedBox(height: 8),
                      ],
                    ],
                  );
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
