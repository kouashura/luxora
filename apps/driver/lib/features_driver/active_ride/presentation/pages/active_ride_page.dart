import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../../domain/entities/active_ride.dart';
import '../providers/active_ride_provider.dart';
import '../widgets/active_ride_card.dart';
import '../widgets/ride_actions_bar.dart';

class ActiveRidePage extends ConsumerStatefulWidget {
  const ActiveRidePage({super.key});

  @override
  ConsumerState<ActiveRidePage> createState() => _ActiveRidePageState();
}

class _ActiveRidePageState extends ConsumerState<ActiveRidePage> {
  bool _hasNavigated = false;

  @override
  Widget build(BuildContext context) {
    // ✅ Détecte la fin de course et navigue une seule fois
    ref.listen<AsyncValue<ActiveRide?>>(
      activeRideProvider,
      (prev, next) {
        final ride = next.valueOrNull;
        if (ride == null) return;
        if (ride.status != ActiveRideStatus.completed) return;
        if (_hasNavigated) return;

        _hasNavigated = true;

        // Navigue vers l'écran de fin (plein écran)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          context
              .push('${RouteNames.rideCompleted}?bookingId=${ride.bookingId}');
        });
      },
    );

    final rideAsync = ref.watch(activeRideProvider);

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'COURSE EN COURS',
        title: 'Navigation',
      ),
      body: rideAsync.when(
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
              style: LuxoraTextStyles.bodyMedium
                  .copyWith(color: LuxoraColors.error),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (ride) {
          if (ride == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.directions_car_outlined,
                      size: 48,
                      color: LuxoraColors.textTertiary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Aucune course active.',
                      style: LuxoraTextStyles.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                ActiveRideCard(ride: ride),
                const Spacer(),
                RideActionsBar(ride: ride),
                const SizedBox(height: LuxoraSpacing.lg),
              ],
            ),
          );
        },
      ),
    );
  }
}
