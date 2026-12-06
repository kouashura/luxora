import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';

class DriverWelcomePage extends StatelessWidget {
  const DriverWelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),

              // Logo / titre
              Center(
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: LuxoraColors.champagne.withOpacity(0.1),
                    border: Border.all(
                      color: LuxoraColors.champagne.withOpacity(0.4),
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.drive_eta_rounded,
                    size: 36,
                    color: LuxoraColors.champagne,
                  ),
                ),
              ),

              const SizedBox(height: 32),

              Text(
                'Bienvenue\nconducteur.',
                style: LuxoraTextStyles.displayMedium.copyWith(
                  fontSize: 32,
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 16),

              Text(
                'Rejoignez LUXORA et conduisez\nles clients les plus exigeants.',
                style: LuxoraTextStyles.bodyMedium,
                textAlign: TextAlign.center,
              ),

              const Spacer(),

              LuxoraPrimaryButton(
                label: 'Commencer',
                icon: Icons.arrow_forward_rounded,
                onPressed: () => context.go(RouteNames.phoneEntry),
              ),

              const SizedBox(height: 16),

              Text(
                'En continuant, vous acceptez les conditions\nd\'utilisation et la politique de confidentialité.',
                style: LuxoraTextStyles.caption.copyWith(
                  fontSize: 10,
                  color: LuxoraColors.textTertiary,
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: LuxoraSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }
}
