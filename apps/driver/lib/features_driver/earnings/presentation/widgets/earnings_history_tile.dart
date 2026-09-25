import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../domain/entities/earning.dart';

class EarningsHistoryTile extends StatelessWidget {
  const EarningsHistoryTile({super.key, required this.earning});

  final Earning earning;

  @override
  Widget build(BuildContext context) {
    final date =
        DateFormat('dd MMM · HH:mm', 'fr').format(earning.completedAt);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: LuxoraColors.success.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 18,
              color: LuxoraColors.success,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Course terminée',
                  style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  date,
                  style: LuxoraTextStyles.bodySmall.copyWith(
                    fontSize: 11,
                    color: LuxoraColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '+${earning.netAmount.toStringAsFixed(0)} F',
                style: LuxoraTextStyles.labelLarge.copyWith(
                  fontSize: 14,
                  color: LuxoraColors.success,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'sur ${earning.grossAmount.toStringAsFixed(0)} F',
                style: LuxoraTextStyles.caption.copyWith(
                  fontSize: 9,
                  color: LuxoraColors.textTertiary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
