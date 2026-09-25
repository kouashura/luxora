import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../../domain/entities/wallet.dart';
import '../providers/wallet_provider.dart';

class RechargePage extends ConsumerStatefulWidget {
  const RechargePage({super.key});

  @override
  ConsumerState<RechargePage> createState() => _RechargePageState();
}

class _RechargePageState extends ConsumerState<RechargePage> {
  double _amount = 1000;
  WalletTxSource _source = WalletTxSource.orangeMoney;

  final _presets = [500.0, 1000.0, 2000.0, 5000.0, 10000.0];

  Future<void> _recharge() async {
    final ok = await ref.read(walletActionProvider.notifier).recharge(
          amount: _amount,
          source: _source,
          description: 'Recharge ${_source.label}',
        );

    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Recharge de ${_amount.toStringAsFixed(0)} F effectuée.',
          ),
        ),
      );
      Navigator.of(context).pop();
    } else {
      final error = ref.read(walletActionProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error ?? 'Erreur')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(walletActionProvider);

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'PORTEFEUILLE',
        title: 'Recharger',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            Text(
              'Recharger\nmon solde.',
              style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
            ),
            const SizedBox(height: 12),
            Text(
              'Choisissez un montant et une méthode.',
              style: LuxoraTextStyles.bodyMedium,
            ),

            const SizedBox(height: LuxoraSpacing.xl),

            Text(
              'MONTANT',
              style: LuxoraTextStyles.overline.copyWith(
                fontSize: 10,
                color: LuxoraColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in _presets)
                  _AmountChip(
                    amount: p,
                    isSelected: _amount == p,
                    onTap: () => setState(() => _amount = p),
                  ),
              ],
            ),

            const SizedBox(height: LuxoraSpacing.lg),

            Text(
              'MÉTHODE',
              style: LuxoraTextStyles.overline.copyWith(
                fontSize: 10,
                color: LuxoraColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            for (final src in [
              WalletTxSource.orangeMoney,
              WalletTxSource.mtnMoney,
              WalletTxSource.moovMoney,
              WalletTxSource.wave,
              WalletTxSource.agent,
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _SourceTile(
                  source: src,
                  isSelected: _source == src,
                  onTap: () => setState(() => _source = src),
                ),
              ),

            const SizedBox(height: LuxoraSpacing.xl),

            LuxoraPrimaryButton(
              label: 'Recharger ${_amount.toStringAsFixed(0)} F',
              icon: Icons.add_rounded,
              isLoading: state.isLoading,
              onPressed: _recharge,
            ),

            const SizedBox(height: LuxoraSpacing.xxxl),
          ],
        ),
      ),
    );
  }
}

class _AmountChip extends StatelessWidget {
  const _AmountChip({
    required this.amount,
    required this.isSelected,
    required this.onTap,
  });

  final double amount;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? LuxoraColors.champagne.withOpacity(0.15)
              : LuxoraColors.graphite,
          borderRadius: BorderRadius.circular(10),
          border: isSelected
              ? Border.all(color: LuxoraColors.champagne, width: 1.5)
              : null,
        ),
        child: Text(
          '${amount.toStringAsFixed(0)} F',
          style: LuxoraTextStyles.labelMedium.copyWith(
            color: isSelected
                ? LuxoraColors.champagne
                : LuxoraColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.source,
    required this.isSelected,
    required this.onTap,
  });

  final WalletTxSource source;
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
            Expanded(
              child: Text(
                source.label,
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
