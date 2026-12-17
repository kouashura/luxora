import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../booking/presentation/providers/booking_provider.dart';

const _activeStatuses = [
  'pending', 'queued', 'accepted', 'confirmed', 'arrived', 'waiting',
  'in_progress', 'inProgress', 'started', 'paused',
];

/// Course active du client (temps réel), ou null.
final activeBookingProvider = StreamProvider.autoDispose<
    QueryDocumentSnapshot<Map<String, dynamic>>?>((ref) {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return Stream.value(null);
  return FirebaseFirestore.instance
      .collection('bookings')
      .where('clientId', isEqualTo: uid)
      .where('status', whereIn: _activeStatuses)
      .limit(1)
      .snapshots()
      .map((s) => s.docs.isEmpty ? null : s.docs.first);
});

/// Bannière d'accueil : ramène au suivi d'une course non terminée.
class ActiveRideBanner extends ConsumerWidget {
  const ActiveRideBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(activeBookingProvider).valueOrNull;
    if (doc == null) return const SizedBox.shrink();
    final status = doc.data()['status'] as String? ?? '';
    final searching = status == 'pending' || status == 'queued';
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          leading: const Icon(Icons.directions_car_filled_rounded),
          title: Text(searching ? 'Recherche de chauffeur en cours' : 'Course en cours'),
          subtitle: const Text('Appuyez pour revenir au suivi'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () {
            ref.read(bookingProvider.notifier).resume(doc.id);
            context.push(RouteNames.rideTracking);
          },
        ),
      ),
    );
  }
}
