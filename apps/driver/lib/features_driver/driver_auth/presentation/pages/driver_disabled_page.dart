import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luxora_driver/design_system/components/buttons/luxora_primary_button.dart';
import 'package:luxora_driver/design_system/foundations/colors/luxora_colors.dart';
import 'package:luxora_driver/design_system/foundations/typography/luxora_text_styles.dart';
import 'package:luxora_driver/design_system/layouts/luxora_scaffold.dart';

import '../providers/driver_auth_provider.dart';

/// Affiché à un chauffeur désactivé par l'équipe Luxora.
class DriverDisabledPage extends ConsumerWidget {
  const DriverDisabledPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopScope(
      canPop: false,
      child: LuxoraScaffold(
        scrollable: false,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.block_rounded,
                    size: 64, color: LuxoraColors.error),
                const SizedBox(height: 24),
                Text(
                  'Compte désactivé.',
                  textAlign: TextAlign.center,
                  style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
                ),
                const SizedBox(height: 12),
                Text(
                  'Votre compte chauffeur a été désactivé par Luxora. '
                  'Pour en connaître la raison ou le réactiver, '
                  'contactez le support.',
                  textAlign: TextAlign.center,
                  style: LuxoraTextStyles.bodyMedium,
                ),
                const SizedBox(height: 32),
                LuxoraPrimaryButton(
                  label: 'Se déconnecter',
                  icon: Icons.logout_rounded,
                  onPressed: () =>
                      ref.read(driverSignupProvider.notifier).signOut(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
