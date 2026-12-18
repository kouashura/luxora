import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/stats_provider.dart';
import '../widgets/revenue_chart.dart';
import '../widgets/my_score_card.dart';
import '../widgets/stats_grid.dart';

class DriverStatsPage extends ConsumerWidget {
  const DriverStatsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(driverStatsProvider);

    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      body: SafeArea(
        child: statsAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(
              color: LuxoraColors.champagne,
            ),
          ),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Erreur : $e',
                style: LuxoraTextStyles.bodyMedium.copyWith(
                  color: LuxoraColors.error,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          data: (stats) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),
                  Text(
                    'STATISTIQUES',
                    style: LuxoraTextStyles.overline.copyWith(
                      fontSize: 10,
                      color: LuxoraColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Mes stats.',
                    style: LuxoraTextStyles.displayMedium
                        .copyWith(fontSize: 28),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Votre activité en un coup d\'œil.',
                    style: LuxoraTextStyles.bodyMedium,
                  ),

                  const SizedBox(height: LuxoraSpacing.xl),

                  const MyScoreCard(),

                  const SizedBox(height: 20),

                  StatsGrid(stats: stats),

                  const SizedBox(height: 20),

                  RevenueChart(stats: stats.dailyStats),

                  const SizedBox(height: 20),

                  // Top clients
                  if (stats.topClients.isNotEmpty) ...[
                    Text(
                      'TOP CLIENTS',
                      style: LuxoraTextStyles.overline.copyWith(
                        fontSize: 10,
                        color: LuxoraColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final c in stats.topClients) ...[
                      _TopClientTile(client: c),
                      const SizedBox(height: 8),
                    ],
                  ],

                  const SizedBox(height: LuxoraSpacing.xxxl),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TopClientTile extends StatelessWidget {
  const _TopClientTile({required this.client});

  final dynamic client;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: LuxoraColors.champagne.withOpacity(0.15),
            ),
            child: const Icon(
              Icons.person_rounded,
              size: 20,
              color: LuxoraColors.champagne,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  client.name as String,
                  style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  '${client.trips} courses',
                  style: LuxoraTextStyles.bodySmall.copyWith(
                    fontSize: 11,
                    color: LuxoraColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${(client.totalSpent as double).toStringAsFixed(0)} F',
            style: LuxoraTextStyles.labelLarge.copyWith(
              fontSize: 14,
              color: LuxoraColors.champagne,
            ),
          ),
        ],
      ),
    );
  }
}
