import 'package:flutter/material.dart';

import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';

class DriverInfoCard extends StatelessWidget {
  const DriverInfoCard({
    super.key,
    this.name,
    this.rating,
    this.vehicle,
    this.plate,
  });

  final String? name;
  final double? rating;
  final String? vehicle;
  final String? plate;

  String get _initials {
    final n = (name ?? '').trim();
    if (n.isEmpty) return 'LX';
    final parts = n.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return n[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final hasName = (name ?? '').trim().isNotEmpty;
    final hasPlate = (plate ?? '').trim().isNotEmpty;
    final hasVehicle = (vehicle ?? '').trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [LuxoraColors.graphite, LuxoraColors.obsidian],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: LuxoraColors.champagne.withOpacity(0.55),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: LuxoraColors.champagne.withOpacity(0.12),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'VOTRE CHAUFFEUR',
            style: LuxoraTextStyles.overline.copyWith(
              fontSize: 10,
              letterSpacing: 2,
              color: LuxoraColors.champagne,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: LuxoraColors.obsidian,
                  border: Border.all(color: LuxoraColors.champagne, width: 2),
                ),
                child: Text(
                  _initials,
                  style: LuxoraTextStyles.displayMedium.copyWith(
                    fontSize: 22,
                    color: LuxoraColors.champagne,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasName ? name! : 'Chauffeur Luxora',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          LuxoraTextStyles.titleMedium.copyWith(fontSize: 19),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded,
                            size: 16, color: LuxoraColors.champagne),
                        const SizedBox(width: 4),
                        Text(
                          rating != null
                              ? rating!.toStringAsFixed(2)
                              : 'Nouveau',
                          style:
                              LuxoraTextStyles.bodySmall.copyWith(fontSize: 13),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: LuxoraColors.champagne.withOpacity(0.25)),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.directions_car_filled_rounded,
                  size: 22, color: LuxoraColors.champagne),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  hasVehicle ? vehicle! : 'Véhicule en cours d\'attribution',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 14),
                ),
              ),
              if (hasPlate) ...[
                const SizedBox(width: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F1E6),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: LuxoraColors.obsidian, width: 1.5),
                  ),
                  child: Text(
                    plate!.toUpperCase(),
                    style: const TextStyle(
                      color: Color(0xFF111111),
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
