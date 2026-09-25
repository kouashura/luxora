import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/bookings_provider.dart';
import '../widgets/booking_tile.dart';
import '../widgets/bookings_filter_bar.dart';

class DriverBookingsPage extends ConsumerWidget {
  const DriverBookingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(bookingsProvider);
    final stats = ref.watch(bookingsStatsProvider);

    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'COURSES',
                    style: LuxoraTextStyles.overline.copyWith(
                      fontSize: 10,
                      color: LuxoraColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Votre historique.',
                    style: LuxoraTextStyles.displayMedium
                        .copyWith(fontSize: 28),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Retrouvez toutes vos courses passées.',
                    style: LuxoraTextStyles.bodyMedium,
                  ),
                  const SizedBox(height: LuxoraSpacing.lg),
                  _StatsRow(stats: stats),
                  const SizedBox(height: LuxoraSpacing.lg),
                  const BookingsFilterBar(),
                  const SizedBox(height: LuxoraSpacing.lg),
                ],
              ),
            ),
            Expanded(
              child: bookingsAsync.when(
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
                      style: LuxoraTextStyles.bodySmall
                          .copyWith(color: LuxoraColors.error),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                data: (bookings) {
                  if (bookings.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.receipt_long_outlined,
                              size: 48,
                              color: LuxoraColors.textTertiary,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Aucune course sur cette période.',
                              style: LuxoraTextStyles.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: bookings.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 8),
                    itemBuilder: (_, i) =>
                        BookingTile(
                          booking: bookings[i],
                          onTap: () => context.push(
                            '/bookings/${bookings[i].id}',
                          ),
                        ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.stats});

  final BookingsStats stats;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _StatBox(
          label: 'Courses',
          value: '${stats.count}',
        ),
        const SizedBox(width: 8),
        _StatBox(
          label: 'Revenus nets',
          value: '${stats.totalNet.toStringAsFixed(0)} F',
        ),
        const SizedBox(width: 8),
        _StatBox(
          label: 'Km',
          value: stats.totalKm.toStringAsFixed(1),
        ),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: LuxoraColors.graphite,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 14),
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
      ),
    );
  }
}
