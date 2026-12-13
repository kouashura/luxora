import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/driver_stats.dart';

class StatsRepository {
  StatsRepository(this._firestore);

  final FirebaseFirestore _firestore;

  /// Calcule les stats depuis les bookings + drivers.
  Stream<DriverStats> watchStats(String driverId) {
    return _firestore
        .collection('bookings')
        .where('driverId', isEqualTo: driverId)
        .limit(500)
        .snapshots()
        .asyncMap((snap) async {
      int totalTrips = 0;
      double totalEarnings = 0;
      double totalCommission = 0;
      double totalKm = 0;
      int totalMinutes = 0;
      int acceptedCount = 0;
      int declinedCount = 0;

      final dailyMap = <String, DailyStat>{};
      final clientMap = <String, _ClientAgg>{};

      for (final doc in snap.docs) {
        final data = doc.data();
        final status = data['status'] as String? ?? '';

        if (status == 'completed') {
          totalTrips++;
          acceptedCount++;

          final price = (data['estimatedPrice'] as num?)?.toDouble() ?? 0;
          final rate = (data['commissionRate'] as num?)?.toDouble() ?? 0.15;
          final km = (data['distanceKm'] as num?)?.toDouble() ?? 0;
          final min = (data['durationMin'] as num?)?.toInt() ?? 0;

          totalEarnings += price;
          totalCommission += price * rate;
          totalKm += km;
          totalMinutes += min;

          // Daily
          final completedAt = (data['completedAt'] as Timestamp?)?.toDate();
          if (completedAt != null) {
            final key =
                '${completedAt.year}-${completedAt.month}-${completedAt.day}';
            final date = DateTime(
              completedAt.year,
              completedAt.month,
              completedAt.day,
            );
            final existing = dailyMap[key];
            dailyMap[key] = DailyStat(
              date: date,
              trips: (existing?.trips ?? 0) + 1,
              earnings: (existing?.earnings ?? 0) + price * (1 - rate),
            );
          }

          // Top clients
          final clientId = data['clientId'] as String? ?? 'unknown';
          final clientName =
              data['clientName'] as String? ?? 'Client';
          final agg = clientMap[clientId] ?? _ClientAgg(name: clientName);
          clientMap[clientId] = _ClientAgg(
            name: clientName,
            trips: agg.trips + 1,
            totalSpent: agg.totalSpent + price,
          );
        } else if (status == 'accepted') {
          acceptedCount++;
        } else if (status == 'cancelled' || status == 'declined') {
          declinedCount++;
        }
      }

      // Récupère le profil chauffeur
      final driverDoc =
          await _firestore.collection('drivers').doc(driverId).get();
      final driverData = driverDoc.data() ?? {};

      // Tri daily desc
      final dailyList = dailyMap.values.toList()
        ..sort((a, b) => a.date.compareTo(b.date));
      final last7 = dailyList.length > 7
          ? dailyList.sublist(dailyList.length - 7)
          : dailyList;

      // Tri top clients
      final topClients = clientMap.values
          .map((c) => TopClient(
                name: c.name,
                trips: c.trips,
                totalSpent: c.totalSpent,
              ))
          .toList()
        ..sort((a, b) => b.totalSpent.compareTo(a.totalSpent));

      final total = acceptedCount + declinedCount;
      final acceptanceRate = total == 0 ? 0.0 : acceptedCount / total;

      return DriverStats(
        totalTrips: totalTrips,
        totalEarnings: totalEarnings,
        totalCommission: totalCommission,
        totalKm: totalKm,
        totalMinutes: totalMinutes,
        rating: (driverData['rating'] as num?)?.toDouble() ?? 5.0,
        acceptanceRate: acceptanceRate,
        acceptedCount: acceptedCount,
        declinedCount: declinedCount,
        onlineHours: totalMinutes / 60.0,
        dailyStats: last7,
        topClients: topClients.take(5).toList(),
      );
    });
  }
}

class _ClientAgg {
  const _ClientAgg({
    required this.name,
    this.trips = 0,
    this.totalSpent = 0,
  });

  final String name;
  final int trips;
  final double totalSpent;
}
