import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../../domain/entities/payout_method.dart';
import '../providers/earnings_provider.dart';

class PayoutPage extends ConsumerStatefulWidget {
  const PayoutPage({super.key});

  @override
  ConsumerState<PayoutPage> createState() => _PayoutPageState();
}

class _PayoutPageState extends ConsumerState<PayoutPage> {
  PayoutOperator _selected = PayoutOperator.orangeMoney;

  @override
  void initState() {
    super.initState();
    final m = ref.read(payoutMethodProvider).valueOrNull;
    if (m != null) _selected = m.operator;
  }

  Future<void> _request() async {
    final summary = ref.read(earningsSummaryProvider);
    final ok = await ref.read(payoutActionProvider.notifier).request(
          amount: summary.balance,
          method: _selected.label,
        );

    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Demande de virement envoyée.')),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(earningsSummaryProvider);
    final state = ref.watch(payoutActionProvider);

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'REVENUS',
        title: 'Virement',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            Text(
              'Demander\nun virement.',
              style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
            ),
            const SizedBox(height: 12),
            Text(
              'Le virement sera traité sous 24-48h.',
              style: LuxoraTextStyles.bodyMedium,
            ),
            const SizedBox(height: LuxoraSpacing.xl),

            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: LuxoraColors.graphite,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MONTANT',
                    style: LuxoraTextStyles.overline.copyWith(
                      fontSize: 9,
                      color: LuxoraColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${summary.balance.toStringAsFixed(0)} ${summary.currency}',
                    style: LuxoraTextStyles.displayMedium.copyWith(
                      fontSize: 32,
                      color: LuxoraColors.champagne,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: LuxoraSpacing.lg),

            Text(
              'OPÉRATEUR',
              style: LuxoraTextStyles.overline.copyWith(
                fontSize: 10,
                color: LuxoraColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            for (final op in PayoutOperator.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _MethodTile(
                  operator: op,
                  isSelected: _selected == op,
                  onTap: () => setState(() => _selected = op),
                ),
              ),

            if (state.error != null)
              Text(
                state.error!,
                style: LuxoraTextStyles.bodySmall.copyWith(
                  color: LuxoraColors.error,
                  fontSize: 12,
                ),
              ),

            LuxoraPrimaryButton(
              label: 'Confirmer le virement',
              icon: Icons.check_rounded,
              isLoading: state.isLoading,
              onPressed: summary.balance > 0 ? _request : null,
            ),
            const SizedBox(height: LuxoraSpacing.lg),
          ],
        ),
      ),
    );
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.operator,
    required this.isSelected,
    required this.onTap,
  });

  final PayoutOperator operator;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: LuxoraColors.graphite,
          borderRadius: BorderRadius.circular(12),
          border: isSelected
              ? Border.all(color: LuxoraColors.champagne, width: 1.5)
              : null,
        ),
        child: Row(
          children: [
            Text(operator.emoji, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                operator.label,
                style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 15),
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle_rounded,
                color: LuxoraColors.champagne,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}
