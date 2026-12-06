import 'package:flutter/material.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../domain/entities/wallet.dart';

class WalletCard extends StatelessWidget {
  const WalletCard({super.key, required this.wallet});

  final Wallet wallet;

  @override
  Widget build(BuildContext context) {
    final isLow = wallet.isLow;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isLow
              ? LuxoraColors.error.withOpacity(0.5)
              : LuxoraColors.champagne.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'SOLDE PORTEFEUILLE',
                style: LuxoraTextStyles.overline.copyWith(
                  fontSize: 9,
                  color: LuxoraColors.textTertiary,
                  letterSpacing: 1,
                ),
              ),
              const Spacer(),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: isLow
                      ? LuxoraColors.error
                      : LuxoraColors.success,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                isLow ? 'BAS' : 'OK',
                style: LuxoraTextStyles.caption.copyWith(
                  fontSize: 9,
                  color: isLow
                      ? LuxoraColors.error
                      : LuxoraColors.success,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${wallet.balance.toStringAsFixed(0)} ${wallet.currency}',
            style: LuxoraTextStyles.displayMedium.copyWith(
              fontSize: 36,
              color: isLow
                  ? LuxoraColors.error
                  : LuxoraColors.champagne,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Minimum requis : '
            '${wallet.minBalance.toStringAsFixed(0)} ${wallet.currency}',
            style: LuxoraTextStyles.bodySmall.copyWith(
              fontSize: 11,
              color: LuxoraColors.textTertiary,
            ),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: wallet.progressToMin,
              minHeight: 6,
              backgroundColor: LuxoraColors.charcoal,
              valueColor: AlwaysStoppedAnimation(
                isLow ? LuxoraColors.error : LuxoraColors.champagne,
              ),
            ),
          ),
          if (isLow) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: LuxoraColors.error.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: LuxoraColors.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Rechargez pour recevoir des courses.',
                      style: LuxoraTextStyles.bodySmall.copyWith(
                        fontSize: 11,
                        color: LuxoraColors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              _MiniStat(
                label: 'Revenus totaux',
                value: '${wallet.totalEarnings.toStringAsFixed(0)} F',
              ),
              const SizedBox(width: 12),
              _MiniStat(
                label: 'Commissions',
                value: '-${wallet.totalCommission.toStringAsFixed(0)} F',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 13),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: LuxoraTextStyles.caption.copyWith(
              fontSize: 9,
              color: LuxoraColors.textTertiary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
