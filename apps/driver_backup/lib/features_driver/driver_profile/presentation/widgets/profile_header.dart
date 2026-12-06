import 'package:flutter/material.dart';

import '../../../../../design_system/components/media/luxora_avatar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../domain/entities/driver_profile.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, required this.profile});

  final DriverProfile profile;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: LuxoraColors.champagne.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              LuxoraAvatar(
                initials: profile.initials,
                size: 64,
                goldBorder: true,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.displayName,
                      style: LuxoraTextStyles.titleMedium.copyWith(
                        fontSize: 20,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: profile.isOnline
                                ? LuxoraColors.success
                                : LuxoraColors.error,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          profile.isOnline ? 'En ligne' : 'Hors ligne',
                          style: LuxoraTextStyles.bodySmall.copyWith(
                            color: profile.isOnline
                                ? LuxoraColors.success
                                : LuxoraColors.textTertiary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _StatBox(
                label: 'Note',
                value: profile.rating.toStringAsFixed(2),
                icon: Icons.star_rounded,
              ),
              const SizedBox(width: 8),
              _StatBox(
                label: 'Courses',
                value: '${profile.tripCount}',
                icon: Icons.receipt_long_rounded,
              ),
              const SizedBox(width: 8),
              _StatBox(
                label: 'Ans',
                value: '${profile.yearsOfService}',
                icon: Icons.workspace_premium_rounded,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: LuxoraColors.charcoal,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, size: 16, color: LuxoraColors.champagne),
            const SizedBox(height: 4),
            Text(
              value,
              style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: LuxoraTextStyles.caption.copyWith(
                fontSize: 9,
                color: LuxoraColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
