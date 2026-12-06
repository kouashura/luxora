import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../domain/entities/earning.dart';

class PayoutTile extends StatelessWidget {
  const PayoutTile({super.key, required this.payout});

  final PayoutRequest payout;

  Color get _statusColor {
    switch (payout.status) {
      case PayoutStatus.completed:
        return LuxoraColors.success;
      case PayoutStatus.pending:
      case PayoutStatus.processing:
        return LuxoraColors.champagne;
      case PayoutStatus.failed:
        return LuxoraColors.error;
    }
  }

  IconData get _statusIcon {
    switch (payout.status) {
      case PayoutStatus.completed:
        return Icons.check_rounded;
      case PayoutStatus.pending:
      case PayoutStatus.processing:
        return Icons.hourglass_top_rounded;
      case PayoutStatus.failed:
        return Icons.error_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final date =
        DateFormat('dd MMM yyyy · HH:mm', 'fr').format(payout.requestedAt);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _statusColor.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _statusColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(_statusIcon, size: 18, color: _statusColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Virement · ${payout.method}',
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
                '-${payout.amount.toStringAsFixed(0)} F',
                style: LuxoraTextStyles.labelLarge.copyWith(
                  fontSize: 14,
                  color: _statusColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                payout.status.label,
                style: LuxoraTextStyles.caption.copyWith(
                  fontSize: 9,
                  color: _statusColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
