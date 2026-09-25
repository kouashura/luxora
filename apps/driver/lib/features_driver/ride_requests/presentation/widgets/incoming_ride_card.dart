import 'package:flutter/material.dart';

import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../domain/entities/ride_request.dart';

class IncomingRideCard extends StatelessWidget {
  const IncomingRideCard({
    super.key,
    required this.request,
    required this.onAccept,
    required this.onDecline,
    this.isProcessing = false,
  });

  final RideRequest request;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final bool isProcessing;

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
          // Header
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: LuxoraColors.champagne.withOpacity(0.15),
                ),
                child: const Icon(
                  Icons.local_taxi_rounded,
                  size: 18,
                  color: LuxoraColors.champagne,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nouvelle course',
                      style: LuxoraTextStyles.labelLarge
                          .copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      request.clientName ?? 'Client',
                      style: LuxoraTextStyles.bodySmall.copyWith(
                        fontSize: 11,
                        color: LuxoraColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${request.estimatedPrice.toStringAsFixed(0)} F',
                style: LuxoraTextStyles.labelLarge.copyWith(
                  fontSize: 16,
                  color: LuxoraColors.champagne,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Trajet
          _AddressRow(
            icon: Icons.my_location_rounded,
            label: 'DÉPART',
            address: request.pickupAddress,
          ),
          const SizedBox(height: 8),
          _AddressRow(
            icon: Icons.location_on_rounded,
            label: 'ARRIVÉE',
            address: request.destinationAddress,
          ),

          if (request.distanceKm != null || request.durationMin != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if (request.distanceKm != null)
                  Text(
                    '${request.distanceKm!.toStringAsFixed(1)} km',
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      fontSize: 11,
                      color: LuxoraColors.textTertiary,
                    ),
                  ),
                if (request.distanceKm != null &&
                    request.durationMin != null)
                  const SizedBox(width: 8),
                if (request.durationMin != null)
                  Text(
                    '${request.durationMin} min',
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      fontSize: 11,
                      color: LuxoraColors.textTertiary,
                    ),
                  ),
              ],
            ),
          ],

          const SizedBox(height: 16),

          // Actions
          if (isProcessing)
            const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: LuxoraColors.champagne,
                ),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onDecline,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(
                        color: LuxoraColors.divider,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      'Refuser',
                      style: LuxoraTextStyles.labelMedium.copyWith(
                        color: LuxoraColors.textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: LuxoraPrimaryButton(
                    label: 'Accepter',
                    icon: Icons.check_rounded,
                    onPressed: onAccept,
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
  });

  final IconData icon;
  final String label;
  final String address;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: LuxoraColors.champagne),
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
