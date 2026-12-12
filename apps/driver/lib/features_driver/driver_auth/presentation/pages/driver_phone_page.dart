import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/components/inputs/luxora_text_field.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/driver_auth_provider.dart';

class DriverPhonePage extends ConsumerStatefulWidget {
  const DriverPhonePage({super.key});

  @override
  ConsumerState<DriverPhonePage> createState() => _DriverPhonePageState();
}

class _DriverPhonePageState extends ConsumerState<DriverPhonePage> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();

    final ok = await ref
        .read(driverSignupProvider.notifier)
        .sendOtp(_controller.text.trim());

    if (!mounted) return;

    if (ok) {
      context.go(RouteNames.otpVerification);
    } else {
      final error = ref.read(driverSignupProvider).error;
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(driverSignupProvider);

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'INSCRIPTION',
        title: 'Email',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              Text(
                'Votre adresse\nemail.',
                style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
              ),
              const SizedBox(height: 12),
              Text(
                'Nous vous enverrons un code de vérification à 6 chiffres.',
                style: LuxoraTextStyles.bodyMedium,
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              LuxoraTextField(
                controller: _controller,
                label: 'Adresse email',
                hint: 'vous@exemple.com',
                prefixIcon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _sendOtp(),
                validator: (v) {
                  final value = v?.trim() ?? '';
                  if (value.isEmpty) return 'Email requis';
                  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(value)) {
                    return 'Email invalide';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 12),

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
                        'Le code est valable 5 minutes. Pensez à vérifier vos spams.',
                        style: LuxoraTextStyles.bodySmall.copyWith(
                          color: LuxoraColors.champagne,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              LuxoraPrimaryButton(
                label: 'Envoyer le code',
                icon: Icons.arrow_forward_rounded,
                isLoading: state.isLoading,
                onPressed: _sendOtp,
              ),

              const SizedBox(height: LuxoraSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }
}
