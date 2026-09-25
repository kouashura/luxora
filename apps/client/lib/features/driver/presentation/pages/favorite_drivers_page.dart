import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../design_system/components/feedback/luxora_empty_state.dart';
import '../../../../design_system/components/feedback/luxora_skeleton.dart';
import '../../../../design_system/components/feedback/luxora_toast.dart';
import '../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../design_system/layouts/luxora_scaffold.dart';
import '../../domain/entities/driver.dart';
import '../providers/driver_provider.dart';
import '../widgets/driver_favorite_card.dart';

class FavoriteDriversPage extends ConsumerWidget {
  const FavoriteDriversPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesAsync = ref.watch(favoriteDriversProvider);
    final actionState = ref.watch(favoriteActionProvider);

    return LuxoraScaffold(
      applyPadding: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'Préférences',
        title: 'Chauffeurs favoris',
      ),
      body: favoritesAsync.when(
        loading: () => const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: 16),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: LuxoraSkeletonHero(height: 120),
            ),
            SizedBox(height: 20),
            LuxoraSkeletonList(count: 3),
          ],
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
        data: (drivers) {
          if (drivers.isEmpty) {
            return const LuxoraEmptyState(
              icon: Icons.star_outline_rounded,
              title: 'Aucun favori',
              message:
                  'Vos chauffeurs préférés apparaîtront ici.\n'
                  'Ajoutez-en après un trajet mémorable.',
            );
          }

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),

                Text(
                  'Vos chauffeurs\nde confiance.',
                  style: LuxoraTextStyles.displayMedium
                      .copyWith(fontSize: 28),
                ),
                const SizedBox(height: 12),
                Text(
                  '${drivers.length} chauffeur'
                  '${drivers.length > 1 ? 's' : ''} dans votre cercle privé.',
                  style: LuxoraTextStyles.bodyMedium,
                ),

                const SizedBox(height: LuxoraSpacing.xl),

                for (final driver in drivers) ...[
                  DriverFavoriteCard(
                    driver: driver,
                    isRemoving:
                        actionState.processingIds.contains(driver.id),
                    onTap: () => _showDriverSheet(context, driver),
                    onToggleFavorite: () async {
                      final ok = await ref
                          .read(favoriteActionProvider.notifier)
                          .toggle(driver.id, isFavorite: false);
                      if (!context.mounted) return;
                      if (ok) {
                        LuxoraToast.show(
                          context,
                          message:
                              '${driver.displayName} retiré des favoris.',
                          variant: LuxoraToastVariant.neutral,
                        );
                      } else {
                        final err =
                            ref.read(favoriteActionProvider).error;
                        LuxoraToast.show(
                          context,
                          message: err ?? 'Erreur',
                          variant: LuxoraToastVariant.error,
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                ],

                const SizedBox(height: LuxoraSpacing.xl),

                Center(
                  child: Text(
                    'Vos favoris sont prioritaires lors de la réservation.',
                    style: LuxoraTextStyles.caption.copyWith(fontSize: 10),
                    textAlign: TextAlign.center,
                  ),
                ),

                const SizedBox(height: LuxoraSpacing.xxxl),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showDriverSheet(BuildContext context, Driver driver) {
    LuxoraToast.show(
      context,
      message: 'Détails de ${driver.displayName} bientôt disponibles.',
    );
  }
}
