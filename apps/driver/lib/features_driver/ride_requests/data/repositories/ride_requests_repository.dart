import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/ride_request.dart';

class RideRequestsRepository {
  RideRequestsRepository(this._firestore);

  final FirebaseFirestore _firestore;

  Stream<List<RideRequest>> watchPendingRequests() {
    return _firestore
        .collection('bookings')
        .where('status', isEqualTo: 'pending')
        .limit(10)
        .snapshots()
        .map((snap) {
      // ignore: avoid_print
      print('📥 [RIDES] ${snap.docs.length} bookings pending');
      return snap.docs.map(_fromDoc).toList();
    });
  }

  Future<void> acceptRide({
    required String bookingId,
    required String driverId,
    double? latitude,
    double? longitude,
  }) async {
    final data = <String, dynamic>{
      'driverId': driverId,
      'status': 'accepted',
      'acceptedAt': FieldValue.serverTimestamp(),
    };

    // Initialise la position du chauffeur pour le tracking client
    if (latitude != null && longitude != null) {
      data['driverLocation'] = GeoPoint(latitude, longitude);
      data['driverLocationUpdatedAt'] = FieldValue.serverTimestamp();
    }

    // Infos du chauffeur copiees pour le client
    try {
      final d = await _firestore.collection('drivers').doc(driverId).get();
      final m = d.data() ?? {};
      final name =
          '${m['firstName'] ?? ''} ${m['lastName'] ?? ''}'.trim();
      if (name.isNotEmpty) data['driverName'] = name;
      if ((m['phoneNumber'] ?? '').toString().isNotEmpty) {
        data['driverPhone'] = m['phoneNumber'];
      }
      if ((m['vehicleModel'] ?? '').toString().isNotEmpty) {
        data['driverVehicle'] = m['vehicleModel'];
      }
      if ((m['vehiclePlate'] ?? '').toString().isNotEmpty) {
        data['driverPlate'] = m['vehiclePlate'];
      }
      if (m['rating'] is num) data['driverRating'] = m['rating'];
    } catch (_) {}

    await _firestore.collection('bookings').doc(bookingId).set(
      data,
      SetOptions(merge: true),
    );
  }

  Future<void> declineRide({
    required String bookingId,
    required String driverId,
  }) async {
    await _firestore.collection('bookings').doc(bookingId).update({
      'declinedBy': FieldValue.arrayUnion([driverId]),
    });
  }

  RideRequest _fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return RideRequest(
      bookingId: doc.id,
      clientId: data['clientId'] as String? ?? '',
      pickupAddress: data['pickupAddress'] as String? ??
          data['pickup'] as String? ??
          'Adresse inconnue',
      destinationAddress: data['destinationAddress'] as String? ??
          data['destination'] as String? ??
          'Destination inconnue',
      estimatedPrice:
          (data['estimatedPrice'] as num?)?.toDouble() ?? 0.0,
      requestedAt:
          (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      vehicleId: data['vehicleId'] as String?,
      distanceKm: (data['distanceKm'] as num?)?.toDouble(),
      durationMin: (data['durationMin'] as num?)?.toInt(),
      clientName: data['clientName'] as String?,
      quotedPrice: (data['quotedPrice'] as num?)?.toDouble(),
      offerPercent: (data['offerPercent'] as num?)?.toInt(),
      declinedBy: ((data['declinedBy'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      commissionRate: (data['commissionRate'] as num?)?.toDouble() ?? 0.2,
    );
  }
}
