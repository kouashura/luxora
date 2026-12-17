import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../design_system/components/buttons/luxora_ghost_button.dart';
import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/driver_auth_provider.dart';

class DriverPendingPage extends ConsumerWidget {
  const DriverPendingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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

              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: LuxoraColors.champagne.withOpacity(0.1),
                    border: Border.all(
                      color: LuxoraColors.champagne.withOpacity(0.4),
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.hourglass_top_rounded,
                    size: 36,
                    color: LuxoraColors.champagne,
                  ),
                ),
              ),

              const SizedBox(height: 32),

              Text(
                'Candidature\nenvoyée.',
                style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 16),

              Text(
                'Notre équipe vérifie vos informations.\n'
                'Vous serez notifié sous 24h ouvrées.',
                style: LuxoraTextStyles.bodyMedium,
                textAlign: TextAlign.center,
              ),

              const Spacer(),

              if (kDebugMode) ...[
                LuxoraPrimaryButton(
                  label: 'Accéder à l\'app (démo)',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () => context.go(RouteNames.driverHome),
                ),
                const SizedBox(height: 12),
              ],

              LuxoraGhostButton(
                label: 'Modifier ma candidature',
                onPressed: () => context.go(RouteNames.driverKyc),
              ),

              const SizedBox(height: 4),

              LuxoraGhostButton(
                label: 'Se déconnecter',
                onPressed: () async {
                  await ref.read(driverSignupProvider.notifier).signOut();
                  if (context.mounted) context.go(RouteNames.welcome);
                },
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
