import 'package:flutter/material.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../domain/entities/active_ride.dart';
import 'ride_preferences.dart';

class ActiveRideCard extends StatelessWidget {
  const ActiveRideCard({super.key, required this.ride});

  final ActiveRide ride;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: LuxoraColors.champagne.withOpacity(0.4),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Status
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: LuxoraColors.success,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                ride.status.label.toUpperCase(),
                style: LuxoraTextStyles.caption.copyWith(
                  fontSize: 10,
                  color: LuxoraColors.success,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Client
          if (ride.clientName != null)
            Row(
              children: [
                const Icon(
                  Icons.person_rounded,
                  size: 16,
                  color: LuxoraColors.champagne,
                ),
                const SizedBox(width: 8),
                Text(
                  ride.clientName!,
                  style: LuxoraTextStyles.labelLarge
                      .copyWith(fontSize: 14),
                ),
              ],
            ),

          const SizedBox(height: 16),

          // Trajet
          _AddressRow(
            icon: Icons.my_location_rounded,
            label: 'DÉPART',
            address: ride.pickupAddress,
            color: LuxoraColors.success,
          ),
          const SizedBox(height: 12),
          _AddressRow(
            icon: Icons.location_on_rounded,
            label: 'ARRIVÉE',
            address: ride.destinationAddress,
            color: LuxoraColors.error,
          ),

          if (ride.preferences.isNotEmpty) ...[
            const SizedBox(height: 14),
            RidePreferences(ids: ride.preferences),
          ],

          const SizedBox(height: 16),

          // Prix + Distance
          Row(
            children: [
              if (ride.distanceKm != null)
                Text(
                  '${ride.distanceKm!.toStringAsFixed(1)} km',
                  style: LuxoraTextStyles.bodySmall.copyWith(
                    fontSize: 12,
                    color: LuxoraColors.textTertiary,
                  ),
                ),
              if (ride.distanceKm != null && ride.durationMin != null)
                const SizedBox(width: 12),
              if (ride.durationMin != null)
                Text(
                  '${ride.durationMin} min',
                  style: LuxoraTextStyles.bodySmall.copyWith(
                    fontSize: 12,
                    color: LuxoraColors.textTertiary,
                  ),
                ),
              const Spacer(),
              Text(
                '${ride.estimatedPrice.toStringAsFixed(0)} F',
                style: LuxoraTextStyles.labelLarge.copyWith(
                  fontSize: 16,
                  color: LuxoraColors.champagne,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddressRow extends StatelessWidget {
  const _AddressRow({
    required this.icon,
    required this.label,
    required this.address,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String address;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: LuxoraTextStyles.caption.copyWith(
                  fontSize: 9,
                  color: LuxoraColors.textTertiary,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                address,
                style: LuxoraTextStyles.bodySmall.copyWith(
                  fontSize: 13,
                  color: LuxoraColors.textPrimary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
