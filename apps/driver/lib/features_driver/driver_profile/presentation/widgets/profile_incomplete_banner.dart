import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luxora_driver/design_system/foundations/colors/luxora_colors.dart';
import 'package:luxora_driver/design_system/foundations/typography/luxora_text_styles.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/services/providers/driver_location_providers.dart';
import '../pages/driver_vehicle_page.dart';

/// Vrai si le téléphone ou l'immatriculation manque.
final profileIncompleteProvider = StreamProvider<bool>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return Stream.value(false);
  return ref
      .watch(firebaseFirestoreDriverProvider)
      .collection('drivers')
      .doc(uid)
      .snapshots()
      .map<bool>((snap) {
        final d = snap.data();
        if (d == null) return false;
        return (d['phoneNumber'] ?? '').toString().trim().isEmpty ||
            (d['vehiclePlate'] ?? '').toString().trim().isEmpty;
      })
      .distinct();
});

class ProfileIncompleteBanner extends ConsumerWidget {
  const ProfileIncompleteBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(profileIncompleteProvider).valueOrNull ?? false)) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LuxoraColors.champagne.withOpacity(0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.badge_outlined, color: LuxoraColors.champagne),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Profil à compléter',
                    style: LuxoraTextStyles.labelLarge),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Votre téléphone et votre immatriculation sont obligatoires '
            'pour accepter des courses et être rechargé par un agent.',
            style: LuxoraTextStyles.bodySmall.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                    builder: (_) => const DriverVehiclePage()),
              ),
              child: const Text('Compléter'),
            ),
          ),
        ],
      ),
    );
  }
}
