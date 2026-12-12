import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../design_system/components/buttons/luxora_text_button.dart';
import '../../../../../design_system/components/inputs/luxora_code_field.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/driver_auth_provider.dart';

class DriverOtpPage extends ConsumerWidget {
  const DriverOtpPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(driverSignupProvider);
    final phone = state.phoneNumber ?? '';

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'VÉRIFICATION',
        title: 'Code de sécurité',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 24),

            Text(
              'Entrez le code\nà 6 chiffres.',
              style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
            ),
            const SizedBox(height: 12),
            Text(
              'Nous avons envoyé un code à $phone.',
              style: LuxoraTextStyles.bodyMedium,
            ),

            const SizedBox(height: 32),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: LuxoraColors.champagne.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: LuxoraColors.champagne.withOpacity(0.3),
                  width: 0.5,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: LuxoraColors.champagne,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Vérifiez aussi vos spams si rien n\'arrive.',
                      style: LuxoraTextStyles.bodySmall.copyWith(
                        color: LuxoraColors.champagne,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            LuxoraCodeField(
              length: 6,
              onCompleted: (code) async {
                final ok = await ref
                    .read(driverSignupProvider.notifier)
                    .verifyOtp(code);
                if (!context.mounted) return;

                if (ok) {
                  final st = ref.read(driverSignupProvider).status;
                  context.go(
                    st == DriverStatus.approved
                        ? RouteNames.driverHome
                        : st == DriverStatus.pendingReview
                            ? RouteNames.driverPending
                            : RouteNames.driverKyc,
                  );
                } else {
                  final error = ref.read(driverSignupProvider).error;
                  if (error != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(error)),
                    );
                  }
                }
              },
            ),

            const SizedBox(height: 32),

            Center(
              child: LuxoraTextButton(
                label: 'Renvoyer le code',
                onPressed: state.isLoading
                    ? null
                    : () {
                        ref
                            .read(driverSignupProvider.notifier)
                            .sendOtp(state.phoneNumber ?? '');
                      },
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
