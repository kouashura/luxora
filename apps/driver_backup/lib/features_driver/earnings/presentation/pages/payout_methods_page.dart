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

class PayoutMethodsPage extends ConsumerStatefulWidget {
  const PayoutMethodsPage({super.key});

  @override
  ConsumerState<PayoutMethodsPage> createState() =>
      _PayoutMethodsPageState();
}

class _PayoutMethodsPageState
    extends ConsumerState<PayoutMethodsPage> {
  final _phoneController = TextEditingController();
  PayoutOperator _selected = PayoutOperator.orangeMoney;
  bool _initialized = false;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_phoneController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Numéro requis.')),
      );
      return;
    }

    final ok =
        await ref.read(payoutMethodActionProvider.notifier).save(
              PayoutMethod(
                operator: _selected,
                phoneNumber: _phoneController.text.trim(),
                isDefault: true,
              ),
            );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? 'Méthode enregistrée.' : 'Erreur')),
    );

    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final methodAsync = ref.watch(payoutMethodProvider);
    final actionState = ref.watch(payoutMethodActionProvider);

    methodAsync.whenData((m) {
      if (!_initialized && m != null) {
        _selected = m.operator;
        _phoneController.text = m.phoneNumber;
        _initialized = true;
      }
    });

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'REVENUS',
        title: 'Méthode de paiement',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            Text(
              'Méthode de\npaiement.',
              style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
            ),
            const SizedBox(height: 12),
            Text(
              'Choisissez comment recevoir vos virements.',
              style: LuxoraTextStyles.bodyMedium,
            ),

            const SizedBox(height: LuxoraSpacing.xl),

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

            const SizedBox(height: LuxoraSpacing.lg),

            Text(
              'NUMÉRO',
              style: LuxoraTextStyles.overline.copyWith(
                fontSize: 10,
                color: LuxoraColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: LuxoraColors.graphite,
                borderRadius: BorderRadius.circular(12),
              ),
              child: TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                style: const TextStyle(color: LuxoraColors.textPrimary),
                decoration: const InputDecoration(
                  hintText: '+225 07 00 00 00 00',
                  border: InputBorder.none,
                ),
              ),
            ),

            const SizedBox(height: LuxoraSpacing.xl),

            LuxoraPrimaryButton(
              label: 'Enregistrer',
              icon: Icons.check_rounded,
              isLoading: actionState.isLoading,
              onPressed: _save,
            ),

            const SizedBox(height: LuxoraSpacing.xxxl),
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
