import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/services/providers/driver_location_providers.dart';

@immutable
class DriverStats {
  const DriverStats({
    this.earningsToday = 0,
    this.tripsToday = 0,
    this.rating = 5.0,
    this.totalTrips = 0,
  });

  final double earningsToday;
  final int tripsToday;
  final double rating;
  final int totalTrips;
}

final driverStatsProvider = StreamProvider<DriverStats>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();

  final firestore = ref.watch(firebaseFirestoreDriverProvider);
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, now.day);

  return firestore
      .collection('bookings')
      .where('driverId', isEqualTo: uid)
      .where('status', isEqualTo: 'completed')
      .where('completedAt',
          isGreaterThanOrEqualTo: Timestamp.fromDate(start))
      .snapshots()
      .asyncMap((snap) async {
    double earnings = 0;
    for (final doc in snap.docs) {
      final data = doc.data();
      final price = (data['finalPrice'] as num?)?.toDouble() ??
          (data['estimatedPrice'] as num?)?.toDouble() ??
          0;
      final rate = (data['commissionRate'] as num?)?.toDouble() ?? 0.15;
      earnings += price * (1 - rate);
    }

    final driverDoc =
        await firestore.collection('drivers').doc(uid).get();
    final driverData = driverDoc.data() ?? {};

    return DriverStats(
      earningsToday: earnings,
      tripsToday: snap.docs.length,
      rating: (driverData['rating'] as num?)?.toDouble() ?? 5.0,
      totalTrips: (driverData['tripCount'] as int?) ?? 0,
    );
  });
});
