import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../domain/entities/driver_stats.dart';

class RevenueChart extends StatelessWidget {
  const RevenueChart({super.key, required this.stats});

  final List<DailyStat> stats;

  @override
  Widget build(BuildContext context) {
    if (stats.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: LuxoraColors.graphite,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(
          child: Text(
            'Pas assez de données.',
            style: LuxoraTextStyles.bodySmall.copyWith(
              color: LuxoraColors.textTertiary,
              fontSize: 12,
            ),
          ),
        ),
      );
    }

    final maxEarnings = stats
        .map((s) => s.earnings)
        .fold<double>(0, (a, b) => a > b ? a : b);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '7 DERNIERS JOURS',
            style: LuxoraTextStyles.overline.copyWith(
              fontSize: 9,
              color: LuxoraColors.textTertiary,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 120,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final s in stats)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            s.earnings.toStringAsFixed(0),
                            style: LuxoraTextStyles.caption.copyWith(
                              fontSize: 8,
                              color: LuxoraColors.champagne,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Flexible(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 320),
                              height: maxEarnings == 0
                                  ? 4
                                  : (s.earnings / maxEarnings) * 80 + 4,
                              decoration: BoxDecoration(
                                color: s.earnings > 0
                                    ? LuxoraColors.champagne
                                    : LuxoraColors.divider,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            DateFormat('E', 'fr')
                                .format(s.date)
                                .substring(0, 3),
                            style: LuxoraTextStyles.caption.copyWith(
                              fontSize: 8,
                              color: LuxoraColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
