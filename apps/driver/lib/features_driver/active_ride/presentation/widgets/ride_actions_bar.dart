import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../domain/entities/active_ride.dart';
import '../providers/active_ride_provider.dart';
import 'confirm_complete.dart';

class RideActionsBar extends ConsumerWidget {
  const RideActionsBar({super.key, required this.ride});

  final ActiveRide ride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(rideFlowProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.isLoading)
          const Center(
            child: CircularProgressIndicator(
              color: LuxoraColors.champagne,
            ),
          )
        else
          _buildActionButton(context, ref),
      ],
    );
  }

  Widget _buildActionButton(BuildContext context, WidgetRef ref) {
    switch (ride.status) {
      case ActiveRideStatus.accepted:
        return LuxoraPrimaryButton(
          label: 'Je suis en route',
          icon: Icons.navigation_rounded,
          onPressed: () async {
            await ref.read(rideFlowProvider.notifier).updateStatus(
                  bookingId: ride.bookingId,
                  status: ActiveRideStatus.driverArriving,
                );
          },
        );

      case ActiveRideStatus.driverArriving:
        return LuxoraPrimaryButton(
          label: 'Je suis arrivé',
          icon: Icons.location_on_rounded,
          onPressed: () async {
            await ref.read(rideFlowProvider.notifier).updateStatus(
                  bookingId: ride.bookingId,
                  status: ActiveRideStatus.arrived,
                );
          },
        );

      case ActiveRideStatus.arrived:
        return LuxoraPrimaryButton(
          label: 'Démarrer la course',
          icon: Icons.play_arrow_rounded,
          onPressed: () async {
            await ref.read(rideFlowProvider.notifier).updateStatus(
                  bookingId: ride.bookingId,
                  status: ActiveRideStatus.inProgress,
                );
          },
        );

      case ActiveRideStatus.waiting:
        return LuxoraPrimaryButton(
          label: 'Démarrer la course',
          icon: Icons.play_arrow_rounded,
          onPressed: () async {
            await ref.read(rideFlowProvider.notifier).updateStatus(
                  bookingId: ride.bookingId,
                  status: ActiveRideStatus.inProgress,
                );
          },
        );
      case ActiveRideStatus.inProgress:
        return LuxoraPrimaryButton(
          label: 'Terminer la course',
          icon: Icons.check_rounded,
          onPressed: () async {
            if (!await confirmCompleteRide(context)) return;
            await ref
                .read(rideFlowProvider.notifier)
                .completeRide(ride.bookingId);
          },
        );

      case ActiveRideStatus.completed:
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: LuxoraColors.success.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            'Course terminée ✅',
            style: TextStyle(color: LuxoraColors.success),
            textAlign: TextAlign.center,
          ),
        );
    }
  }
}
