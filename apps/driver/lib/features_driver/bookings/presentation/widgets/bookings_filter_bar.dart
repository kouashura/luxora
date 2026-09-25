import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../domain/entities/driver_booking.dart';
import '../providers/bookings_provider.dart';

class BookingsFilterBar extends ConsumerWidget {
  const BookingsFilterBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(bookingsFilterProvider);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final p in BookingsPeriod.values) ...[
            _FilterChip(
              label: p.label,
              isActive: active == p,
              onTap: () =>
                  ref.read(bookingsFilterProvider.notifier).state = p,
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? LuxoraColors.champagne.withOpacity(0.15)
              : LuxoraColors.graphite,
          borderRadius: BorderRadius.circular(999),
          border: isActive
              ? Border.all(color: LuxoraColors.champagne, width: 1)
              : null,
        ),
        child: Text(
          label,
          style: LuxoraTextStyles.labelMedium.copyWith(
            fontSize: 12,
            color: isActive
                ? LuxoraColors.champagne
                : LuxoraColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
