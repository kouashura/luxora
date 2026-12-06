import 'package:flutter/material.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../domain/entities/driver_stats.dart';

class StatsGrid extends StatelessWidget {
  const StatsGrid({super.key, required this.stats});

  final DriverStats stats;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            _StatCard(
              icon: Icons.receipt_long_rounded,
              label: 'Courses',
              value: '${stats.totalTrips}',
            ),
            const SizedBox(width: 8),
            _StatCard(
              icon: Icons.straighten_rounded,
              label: 'Km totaux',
              value: stats.totalKm.toStringAsFixed(1),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _StatCard(
              icon: Icons.attach_money_rounded,
              label: 'Revenus nets',
              value: '${stats.netEarnings.toStringAsFixed(0)} F',
            ),
            const SizedBox(width: 8),
            _StatCard(
              icon: Icons.timer_outlined,
              label: 'Heures',
              value: stats.onlineHours.toStringAsFixed(1),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _StatCard(
              icon: Icons.check_circle_outline_rounded,
              label: 'Taux d\'accept.',
              value: '${(stats.acceptanceRate * 100).toStringAsFixed(0)} %',
            ),
            const SizedBox(width: 8),
            _StatCard(
              icon: Icons.star_rounded,
              label: 'Note',
              value: stats.rating.toStringAsFixed(2),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: LuxoraColors.graphite,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: LuxoraColors.champagne),
            const SizedBox(height: 10),
            Text(
              value,
              style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 18),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: LuxoraTextStyles.caption.copyWith(
                fontSize: 10,
                color: LuxoraColors.textTertiary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
