import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/driver_profile_provider.dart';
import '../widgets/document_tile.dart';

class DriverDocumentsPage extends ConsumerWidget {
  const DriverDocumentsPage({super.key});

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
            child: Text('Erreur : $e'),
          ),
          data: (profile) {
            if (profile == null) {
              return const Center(child: Text('Profil introuvable.'));
            }

            final status = profile.kycStatus;

            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),

                  Text(
                    'DOCUMENTS',
                    style: LuxoraTextStyles.overline.copyWith(
                      fontSize: 10,
                      color: LuxoraColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Mes documents.',
                    style: LuxoraTextStyles.displayMedium
                        .copyWith(fontSize: 28),
                  ),

                  const SizedBox(height: LuxoraSpacing.lg),

                  // Statut global
                  _StatusCard(status: status),

                  const SizedBox(height: LuxoraSpacing.xl),

                  Text(
                    'DOCUMENTS FOURNIS',
                    style: LuxoraTextStyles.overline.copyWith(
                      fontSize: 10,
                      color: LuxoraColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),

                  const DocumentTile(
                    icon: Icons.drive_eta_outlined,
                    title: 'Permis de conduire',
                    isUploaded: true,
                  ),
                  const SizedBox(height: 8),
                  const DocumentTile(
                    icon: Icons.description_outlined,
                    title: 'Carte grise',
                    isUploaded: true,
                  ),
                  const SizedBox(height: 8),
                  const DocumentTile(
                    icon: Icons.shield_outlined,
                    title: 'Assurance véhicule',
                    isUploaded: true,
                  ),
                  const SizedBox(height: 8),
                  const DocumentTile(
                    icon: Icons.face_outlined,
                    title: 'Photo de profil',
                    isUploaded: true,
                  ),
                  const SizedBox(height: 8),
                  const DocumentTile(
                    icon: Icons.directions_car_outlined,
                    title: 'Photo du véhicule',
                    isUploaded: true,
                  ),

                  const SizedBox(height: LuxoraSpacing.xl),

                  Container(
                    padding: const EdgeInsets.all(16),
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
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Pour modifier un document, contactez le support.',
                            style: LuxoraTextStyles.bodySmall.copyWith(
                              fontSize: 11,
                              color: LuxoraColors.champagne,
                            ),
                          ),
                        ),
                      ],
                    ),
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
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    Color color;
    IconData icon;
    String label;
    String subtitle;

    switch (status) {
      case 'approved':
        color = LuxoraColors.success;
        icon = Icons.verified_rounded;
        label = 'Documents vérifiés';
        subtitle = 'Votre compte est validé.';
        break;
      case 'pendingReview':
        color = LuxoraColors.champagne;
        icon = Icons.hourglass_top_rounded;
        label = 'En cours de vérification';
        subtitle = 'Notre équipe examine vos documents.';
        break;
      case 'rejected':
        color = LuxoraColors.error;
        icon = Icons.error_outline_rounded;
        label = 'Documents refusés';
        subtitle = 'Veuillez contacter le support.';
        break;
      default:
        color = LuxoraColors.textTertiary;
        icon = Icons.info_outline_rounded;
        label = 'Documents à fournir';
        subtitle = 'Complétez votre dossier.';
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withOpacity(0.15),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: LuxoraTextStyles.labelLarge.copyWith(
                    fontSize: 15,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: LuxoraTextStyles.bodySmall.copyWith(
                    fontSize: 12,
                    color: LuxoraColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
