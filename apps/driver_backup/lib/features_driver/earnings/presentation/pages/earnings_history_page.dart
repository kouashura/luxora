import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/earnings_provider.dart';
import '../widgets/earnings_history_tile.dart';

class EarningsHistoryPage extends ConsumerWidget {
  const EarningsHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earningsAsync = ref.watch(earningsProvider);

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'REVENUS',
        title: 'Historique',
      ),
      body: earningsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(
            color: LuxoraColors.champagne,
          ),
        ),
        error: (e, _) => Center(child: Text('Erreur : $e')),
        data: (earnings) {
          if (earnings.isEmpty) {
            return Center(
              child: Text(
                'Aucun revenu.',
                style: LuxoraTextStyles.bodyMedium,
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(24),
            itemCount: earnings.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) =>
                EarningsHistoryTile(earning: earnings[i]),
          );
        },
      ),
    );
  }
}
