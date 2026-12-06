import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../domain/cancel_rules.dart';

/// Minutes d'attente du chauffeur au point de depart.
int _waitedMinutes(Map<String, dynamic> d) {
  final status = d['status'] as String?;
  DateTime? since;
  if (status == 'waiting' || status == 'arrived') {
    since = (d['arrivedAt'] as Timestamp?)?.toDate() ??
        (status == 'waiting'
            ? (d['waitingStartedAt'] as Timestamp?)?.toDate()
            : (d['updatedAt'] as Timestamp?)?.toDate());
  }
  if (since == null) return 0;
  final m = DateTime.now().difference(since).inMinutes;
  return m < 0 ? 0 : m;
}

class CancelRideButton extends StatelessWidget {
  const CancelRideButton({
    super.key,
    required this.bookingId,
    this.compact = false,
  });

  final String bookingId;
  final bool compact;

  Future<void> _start(BuildContext context) async {
    final ref = FirebaseFirestore.instance.collection('bookings').doc(bookingId);
    var waited = 0;
    try {
      final snap = await ref.get();
      waited = _waitedMinutes(snap.data() ?? {});
    } catch (_) {}
    if (!context.mounted) return;

    int feeFor(String key) =>
        key == 'client_absent' && waited >= kDriverMaxWaitMinutes
            ? kNoShowFee
            : 0;

    var reason = kDriverCancelReasons.first.key;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final fee = feeFor(reason);
          return AlertDialog(
            backgroundColor: LuxoraColors.graphite,
            title: const Text('Annuler la course ?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Temps d\'attente : $waited min'),
                const SizedBox(height: 8),
                for (final r in kDriverCancelReasons)
                  RadioListTile<String>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(r.label),
                    value: r.key,
                    groupValue: reason,
                    onChanged: (v) => setLocal(() => reason = v ?? reason),
                  ),
                const SizedBox(height: 8),
                Text(
                  fee > 0
                      ? 'Des frais de $fee F seront facturés au client.'
                      : reason == 'client_absent'
                          ? 'Frais client possibles après '
                              '$kDriverMaxWaitMinutes min d\'attente.'
                          : kReassignReasons.contains(reason)
                              ? 'La course sera proposée à un autre chauffeur.'
                              : 'Aucun frais pour le client.',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Non'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Oui, annuler'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true) return;

    try {
      if (kReassignReasons.contains(reason)) {
        final cur = await ref.get();
        final driverId = cur.data()?['driverId'] as String?;
        await ref.update({
          'status': 'pending',
          if (driverId != null)
            'declinedBy': FieldValue.arrayUnion([driverId]),
          'driverCancelCount': FieldValue.increment(1),
          'lastDriverCancelReason': reason,
          'lastDriverCancelledAt': FieldValue.serverTimestamp(),
          'driverId': FieldValue.delete(),
          'driverName': FieldValue.delete(),
          'driverPhone': FieldValue.delete(),
          'driverVehicle': FieldValue.delete(),
          'driverPlate': FieldValue.delete(),
          'driverRating': FieldValue.delete(),
          'driverLocation': FieldValue.delete(),
          'driverLocationUpdatedAt': FieldValue.delete(),
          'acceptedAt': FieldValue.delete(),
          'arrivedAt': FieldValue.delete(),
          'waitingStartedAt': FieldValue.delete(),
          'waitingEndedAt': FieldValue.delete(),
          'pausedAt': FieldValue.delete(),
          'pauseSeconds': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await ref.update({
          'status': 'cancelled',
          'cancelledBy': 'driver',
          'cancelReason': reason,
          'cancellationFee': feeFor(reason),
          'cancelledAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("L'annulation a échoué. Réessayez.")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return FloatingActionButton.small(
        heroTag: null,
        tooltip: 'Annuler la course',
        backgroundColor: LuxoraColors.obsidian,
        foregroundColor: LuxoraColors.error,
        shape: const CircleBorder(side: BorderSide(color: LuxoraColors.error)),
        onPressed: () => _start(context),
        child: const Icon(Icons.close_rounded),
      );
    }
    return TextButton.icon(
      onPressed: () => _start(context),
      icon: const Icon(Icons.close_rounded, color: LuxoraColors.error),
      label: const Text(
        'Annuler la course',
        style: TextStyle(color: LuxoraColors.error),
      ),
    );
  }
}
