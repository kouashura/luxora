import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luxora_driver/core/firebase/providers/current_user_provider.dart';
import 'package:luxora_driver/core/services/providers/driver_location_providers.dart';
import 'package:luxora_driver/design_system/foundations/colors/luxora_colors.dart';
import 'package:luxora_driver/design_system/foundations/typography/luxora_text_styles.dart';
import 'package:luxora_driver/features_driver/active_ride/domain/offline_rules.dart';
import 'package:luxora_driver/features_driver/driver_home/presentation/providers/driver_status_provider.dart';

/// Bouton « Hors ligne ».
/// - client à bord : refus, rien n'est annulé ;
/// - course avant départ : confirmation, puis la course est proposée
///   à un autre chauffeur, sans pénalité ;
/// - sinon : hors ligne immédiat.
Future<void> confirmAndGoOffline(BuildContext context, WidgetRef ref) async {
  final uid = ref.read(firebaseUidProvider);
  var count = 0;
  var onBoard = false;
  if (uid != null) {
    try {
      final snap = await ref
          .read(firebaseFirestoreDriverProvider)
          .collection('bookings')
          .where('driverId', isEqualTo: uid)
          .where('status', whereIn: kOfflineCancelStatuses)
          .get();
      onBoard = snap.docs.any((d) => d.data()['status'] == 'in_progress');
      count = snap.docs.length;
    } catch (_) {
      // Lecture impossible : goOffline() refusera lui-même si un client est à bord.
    }
  }

  if (onBoard) {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: LuxoraColors.graphite,
        title: Text('Client à bord', style: LuxoraTextStyles.labelLarge),
        content: Text(
          'Terminez la course avant de passer hors ligne. '
          "Le client à bord ne peut pas être laissé sans chauffeur.",
          style: LuxoraTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Compris'),
          ),
        ],
      ),
    );
    return;
  }

  if (count > 0) {
    if (!context.mounted) return;
    final text = count > 1
        ? 'Vos $count courses seront proposées à d\'autres chauffeurs. '
            'Aucune pénalité pour vous.'
        : 'Votre course sera proposée à un autre chauffeur. '
            'Aucune pénalité pour vous.';
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: LuxoraColors.graphite,
        title: Text('Passer hors ligne ?', style: LuxoraTextStyles.labelLarge),
        content: Text(text, style: LuxoraTextStyles.bodyMedium),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Rester en ligne'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Passer hors ligne'),
          ),
        ],
      ),
    );
    if (ok != true) return;
  }

  await ref.read(driverStatusProvider.notifier).goOffline();

  if (!context.mounted) return;
  final err = ref.read(driverStatusProvider).error;
  if (err != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
  }
}
