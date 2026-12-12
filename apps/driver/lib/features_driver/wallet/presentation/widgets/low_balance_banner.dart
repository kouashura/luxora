import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luxora_driver/design_system/foundations/colors/luxora_colors.dart';
import 'package:luxora_driver/design_system/foundations/typography/luxora_text_styles.dart';

import '../pages/recharge_page.dart';
import '../providers/ride_eligibility_provider.dart';

class LowBalanceBanner extends ConsumerWidget {
  const LowBalanceBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(balanceInfoProvider).valueOrNull;
    if (info == null || info.canReceive) return const SizedBox.shrink();
    String f(double v) => '${v.toStringAsFixed(0)} F';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LuxoraColors.error.withOpacity(0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance_wallet_outlined,
                  color: LuxoraColors.error),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Solde insuffisant',
                    style: LuxoraTextStyles.labelLarge),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Il vous faut au moins ${f(info.minBalance)} pour recevoir '
            'des courses. Solde actuel : ${f(info.balance)}.',
            style: LuxoraTextStyles.bodySmall.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const RechargePage()),
              ),
              child: const Text('Recharger'),
            ),
          ),
        ],
      ),
    );
  }
}
