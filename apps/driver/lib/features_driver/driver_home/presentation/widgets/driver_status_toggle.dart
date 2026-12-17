import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../providers/driver_status_provider.dart';
import 'confirm_go_offline.dart';

class DriverStatusToggle extends ConsumerWidget {
  const DriverStatusToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(driverStatusProvider);
    final isOnline = state.isOnline;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: isOnline
            ? Border.all(
                color: LuxoraColors.success.withOpacity(0.4),
                width: 1,
              )
            : null,
      ),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isOnline
                  ? LuxoraColors.success.withOpacity(0.15)
                  : LuxoraColors.charcoal,
              border: Border.all(
                color: isOnline
                    ? LuxoraColors.success.withOpacity(0.4)
                    : LuxoraColors.divider,
                width: 1,
              ),
            ),
            child: Icon(
              Icons.power_settings_new_rounded,
              color: isOnline
                  ? LuxoraColors.success
                  : LuxoraColors.textTertiary,
              size: 22,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Statut',
                  style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  isOnline ? 'En ligne' : 'Hors ligne',
                  style: LuxoraTextStyles.bodySmall.copyWith(
                    color: isOnline
                        ? LuxoraColors.success
                        : LuxoraColors.textTertiary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (state.isLoading)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: LuxoraColors.champagne,
              ),
            )
          else
            Switch(
              value: isOnline,
              onChanged: (_) {
                if (isOnline) {
                  confirmAndGoOffline(context, ref);
                } else {
                  ref.read(driverStatusProvider.notifier).toggle();
                }
              },
              activeColor: LuxoraColors.success,
            ),
        ],
      ),
    );
  }
}
