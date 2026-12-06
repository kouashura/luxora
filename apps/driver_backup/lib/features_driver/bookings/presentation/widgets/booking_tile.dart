import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../domain/entities/driver_booking.dart';

class BookingTile extends StatelessWidget {
  const BookingTile({super.key, required this.booking, this.onTap});

  final DriverBooking booking;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final date = DateFormat('dd MMM · HH:mm', 'fr').format(booking.completedAt);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: LuxoraColors.graphite,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  date,
                  style: LuxoraTextStyles.bodySmall.copyWith(
                    fontSize: 11,
                    color: LuxoraColors.textTertiary,
                  ),
                ),
                const Spacer(),
                Text(
                  '+${booking.netAmount.toStringAsFixed(0)} F',
                  style: LuxoraTextStyles.labelLarge.copyWith(
                    fontSize: 14,
                    color: LuxoraColors.success,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _AddressLine(
              icon: Icons.my_location_rounded,
              text: booking.pickupAddress,
              color: LuxoraColors.success,
            ),
            const SizedBox(height: 4),
            _AddressLine(
              icon: Icons.location_on_rounded,
              text: booking.destinationAddress,
              color: LuxoraColors.error,
            ),
            if (booking.distanceKm != null || booking.durationMin != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  if (booking.distanceKm != null)
                    Text(
                      '${booking.distanceKm!.toStringAsFixed(1)} km',
                      style: LuxoraTextStyles.caption.copyWith(
                        fontSize: 10,
                        color: LuxoraColors.textTertiary,
                      ),
                    ),
                  if (booking.distanceKm != null &&
                      booking.durationMin != null)
                    const SizedBox(width: 8),
                  if (booking.durationMin != null)
                    Text(
                      '${booking.durationMin} min',
                      style: LuxoraTextStyles.caption.copyWith(
                        fontSize: 10,
                        color: LuxoraColors.textTertiary,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AddressLine extends StatelessWidget {
  const _AddressLine({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: LuxoraTextStyles.bodySmall.copyWith(fontSize: 12),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
