import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/driver_profile_provider.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_menu_item.dart';

class DriverProfilePage extends ConsumerWidget {
  const DriverProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(driverProfileProvider);

    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      body: SafeArea(
        child: profileAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(
              color: LuxoraColors.champagne,
            ),
          ),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Erreur : $e',
                style: LuxoraTextStyles.bodyMedium.copyWith(
                  color: LuxoraColors.error,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          data: (profile) {
            if (profile == null) {
              return Center(
                child: Text(
                  'Profil introuvable.',
                  style: LuxoraTextStyles.bodyMedium,
                ),
              );
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),

                  Text(
                    'PROFIL',
                    style: LuxoraTextStyles.overline.copyWith(
                      fontSize: 10,
                      color: LuxoraColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Mon compte.',
                    style: LuxoraTextStyles.displayMedium
                        .copyWith(fontSize: 28),
                  ),

                  const SizedBox(height: LuxoraSpacing.lg),

                  ProfileHeader(profile: profile),

                  const SizedBox(height: LuxoraSpacing.lg),

                  Text(
                    'INFORMATIONS',
                    style: LuxoraTextStyles.overline.copyWith(
                      fontSize: 10,
                      color: LuxoraColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),

                  ProfileMenuItem(
                    icon: Icons.person_outline_rounded,
                    label: 'Modifier le profil',
                    subtitle: profile.email ?? 'Nom, email',
                    onTap: () => context.go('/profile/edit'),
                  ),
                  const SizedBox(height: 8),
                  ProfileMenuItem(
                    icon: Icons.directions_car_outlined,
                    label: 'Mon véhicule',
                    subtitle: profile.vehicleModel ?? 'Non renseigné',
                    onTap: () => context.go('/profile/vehicle'),
                  ),
                  const SizedBox(height: 8),
                  ProfileMenuItem(
                    icon: Icons.folder_outlined,
                    label: 'Mes documents',
                    subtitle: _kycLabel(profile.kycStatus),
                    trailing: _kycBadge(profile.kycStatus),
                    onTap: () => context.go('/profile/documents'),
                  ),

                  const SizedBox(height: LuxoraSpacing.lg),

                  Text(
                    'PRÉFÉRENCES',
                    style: LuxoraTextStyles.overline.copyWith(
                      fontSize: 10,
                      color: LuxoraColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),

                  ProfileMenuItem(
                    icon: Icons.notifications_outlined,
                    label: 'Notifications',
                    onTap: () => context.go('/profile/notifications'),
                  ),
                  const SizedBox(height: 8),
                  ProfileMenuItem(
                    icon: Icons.language_rounded,
                    label: 'Langue',
                    subtitle: profile.languages.join(', '),
                    onTap: () => context.go('/profile/language'),
                  ),
                  const SizedBox(height: 8),
                  ProfileMenuItem(
                    icon: Icons.schedule_rounded,
                    label: 'Planning',
                    onTap: () => context.go('/profile/schedule'),
                  ),
                  const SizedBox(height: 8),
                  ProfileMenuItem(
                    icon: Icons.insights_rounded,
                    label: 'Statistiques',
                    onTap: () => context.go('/profile/stats'),
                  ),
                  const SizedBox(height: 8),
                  ProfileMenuItem(
                    icon: Icons.help_outline_rounded,
                    label: 'Aide & support',
                    onTap: () => context.go('/profile/support'),
                  ),

                  const SizedBox(height: LuxoraSpacing.lg),

                  ProfileMenuItem(
                    icon: Icons.logout_rounded,
                    label: 'Se déconnecter',
                    isDestructive: true,
                    trailing: const SizedBox.shrink(),
                    onTap: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          backgroundColor: LuxoraColors.graphite,
                          title: const Text('Se déconnecter ?'),
                          content: const Text(
                            'Vous ne recevrez plus de courses.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, false),
                              child: const Text('Annuler'),
                            ),
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, true),
                              child: const Text('Se déconnecter'),
                            ),
                          ],
                        ),
                      );

                      if (confirmed == true) {
                        final ok = await ref
                            .read(profileActionProvider.notifier)
                            .signOut();
                        if (!context.mounted) return;
                        if (ok) {
                          context.go('/welcome');
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Déconnexion impossible. Réessayez.'),
                            ),
                          );
                        }
                      }
                    },
                  ),

                  const SizedBox(height: LuxoraSpacing.xxxl),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static String _kycLabel(String status) {
    switch (status) {
      case 'approved':
        return 'Vérifiés';
      case 'pendingReview':
        return 'En cours de vérification';
      case 'rejected':
        return 'Refusés — action requise';
      default:
        return 'À fournir';
    }
  }

  static Widget _kycBadge(String status) {
    Color color;
    IconData icon;

    switch (status) {
      case 'approved':
        color = LuxoraColors.success;
        icon = Icons.check_circle_rounded;
        break;
      case 'pendingReview':
        color = LuxoraColors.champagne;
        icon = Icons.hourglass_top_rounded;
        break;
      case 'rejected':
        color = LuxoraColors.error;
        icon = Icons.error_rounded;
        break;
      default:
        color = LuxoraColors.textTertiary;
        icon = Icons.info_rounded;
    }

    return Icon(icon, size: 18, color: color);
  }
}
