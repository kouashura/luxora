import 'package:flutter/material.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../domain/entities/earning.dart';

class EarningsSummaryCard extends StatelessWidget {
  const EarningsSummaryCard({super.key, required this.summary});

  final EarningsSummary summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: LuxoraColors.champagne.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'SOLDE DISPONIBLE',
            style: LuxoraTextStyles.overline.copyWith(
              fontSize: 9,
              color: LuxoraColors.textTertiary,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${summary.balance.toStringAsFixed(0)} ${summary.currency}',
            style: LuxoraTextStyles.displayMedium.copyWith(
              fontSize: 36,
              color: LuxoraColors.champagne,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _MiniStat(
                label: 'Aujourd\'hui',
                value: '${summary.today.toStringAsFixed(0)} F',
              ),
              const SizedBox(width: 12),
              _MiniStat(
                label: 'Cette semaine',
                value: '${summary.week.toStringAsFixed(0)} F',
              ),
              const SizedBox(width: 12),
              _MiniStat(
                label: 'Ce mois',
                value: '${summary.month.toStringAsFixed(0)} F',
              ),
            ],
          ),
          if (summary.pendingPayout > 0) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: LuxoraColors.champagne.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.hourglass_top_rounded,
                    size: 14,
                    color: LuxoraColors.champagne,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Virement en cours : '
                      '${summary.pendingPayout.toStringAsFixed(0)} F',
                      style: LuxoraTextStyles.bodySmall.copyWith(
                        fontSize: 11,
                        color: LuxoraColors.champagne,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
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
