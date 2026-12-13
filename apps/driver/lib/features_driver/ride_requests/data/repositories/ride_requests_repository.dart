import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/ride_request.dart';
import 'package:luxora_driver/features_driver/wallet/domain/wallet_rules.dart';

class RideRequestsRepository {
  RideRequestsRepository(this._firestore);

  final FirebaseFirestore _firestore;

  Stream<List<RideRequest>> watchPendingRequests(String uid) {
    return _firestore
        .collection('bookings')
        .where('status', isEqualTo: 'pending')
        .where('offered', arrayContains: uid)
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
      var name = '${m['firstName'] ?? ''} ${m['lastName'] ?? ''}'.trim();
      if (name.isEmpty) name = (m['fullName'] ?? '').toString().trim();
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
      if ((m['vehicleBrand'] ?? '').toString().isNotEmpty) {
        data['driverBrand'] = m['vehicleBrand'];
      }
      if ((m['vehicleColor'] ?? '').toString().isNotEmpty) {
        data['driverColor'] = m['vehicleColor'];
      }
      if (m['rating'] is num) data['driverRating'] = m['rating'];
    } catch (_) {}

    // Un chauffeur ne peut pas cumuler deux courses.
    final active = await _firestore
        .collection('bookings')
        .where('driverId', isEqualTo: driverId)
        .where('status', whereIn: [
          'accepted',
          'driver_arriving',
          'arrived',
          'waiting',
          'in_progress',
        ])
        .limit(1)
        .get();
    if (active.docs.isNotEmpty) {
      throw StateError('Vous avez déjà une course en cours.');
    }

    // Acceptation atomique : seulement si la course est encore en attente.
    final ref = _firestore.collection('bookings').doc(bookingId);
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final drvSnap =
          await tx.get(_firestore.collection('drivers').doc(driverId));
      final drv = drvSnap.data() ?? {};
      final bal = (drv['walletBalance'] as num?)?.toDouble() ?? 0;
      final minBal = (drv['walletMinBalance'] as num?)?.toDouble() ??
          kDefaultMinBalance;
      if (bal < minBal) {
        throw StateError('Solde insuffisant : rechargez au moins '
            '${minBal.toStringAsFixed(0)} F pour accepter des courses.');
      }
      final cur = snap.data();
      if (cur == null) throw StateError('Course introuvable.');
      if (cur['status'] != 'pending') {
        throw StateError("Cette course n'est plus disponible.");
      }
      final declined = (cur['declinedBy'] as List?) ?? const [];
      if (declined.contains(driverId)) {
        throw StateError('Vous avez refusé cette course.');
      }
      final off = (cur['offered'] as List?) ?? const [];
      if (cur['dispatchPhase'] != null && !off.contains(driverId)) {
        throw StateError("Cette course n'est plus disponible.");
      }
      tx.set(ref, data, SetOptions(merge: true));
    });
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
      commissionRate: (data['commissionRate'] as num?)?.toDouble() ?? 0.15,
      preferences: ((data['preferences'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}
