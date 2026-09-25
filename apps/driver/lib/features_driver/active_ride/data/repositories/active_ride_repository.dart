import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/active_ride.dart';
import '../../../wallet/data/repositories/wallet_repository.dart';

class ActiveRideRepository {
  ActiveRideRepository(this._firestore, this._walletRepo);

  final FirebaseFirestore _firestore;
  final WalletRepository _walletRepo;

  Stream<ActiveRide?> watchActiveRide(String driverId) {
    return _firestore
        .collection('bookings')
        .where('driverId', isEqualTo: driverId)
        .where('status', whereIn: [
          'accepted',
          'driver_arriving',
          'arrived',
          'in_progress',
          'completed',
        ])
        .limit(1)
        .snapshots()
        .map((snap) {
      if (snap.docs.isEmpty) return null;
      return _fromDoc(snap.docs.first);
    });
  }

  /// Accepte une course et initialise la position du chauffeur.
  Future<void> acceptRide({
    required String bookingId,
    required String driverId,
    required double latitude,
    required double longitude,
  }) async {
    await _firestore.collection('bookings').doc(bookingId).set(
      {
        'driverId': driverId,
        'status': 'accepted',
        'acceptedAt': FieldValue.serverTimestamp(),
        'driverLocation': GeoPoint(latitude, longitude),
        'driverLocationUpdatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<void> updateStatus({
    required String bookingId,
    required ActiveRideStatus status,
  }) async {
    await _firestore.collection('bookings').doc(bookingId).update({
      'status': _statusToFirestore(status),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> completeRide(String bookingId) async {
    // Récupère le booking pour calculer la commission
    final snap =
        await _firestore.collection('bookings').doc(bookingId).get();
    final data = snap.data() ?? {};

    final driverId = data['driverId'] as String?;
    final price = (data['estimatedPrice'] as num?)?.toDouble() ?? 0;
    final rate = (data['commissionRate'] as num?)?.toDouble() ?? 0.2;
    final commission = price * rate;

    // Met à jour le booking
    await _firestore.collection('bookings').doc(bookingId).update({
      'status': 'completed',
      'completedAt': FieldValue.serverTimestamp(),
    });

    // Débite la commission du portefeuille
    if (driverId != null && commission > 0) {
      await _walletRepo.debitCommission(
        driverId: driverId,
        amount: commission,
        bookingId: bookingId,
      );
    }
  }

  String _statusToFirestore(ActiveRideStatus status) {
    switch (status) {
      case ActiveRideStatus.accepted:
        return 'accepted';
      case ActiveRideStatus.driverArriving:
        return 'driver_arriving';
      case ActiveRideStatus.arrived:
        return 'arrived';
      case ActiveRideStatus.inProgress:
        return 'in_progress';
      case ActiveRideStatus.completed:
        return 'completed';
    }
  }

  ActiveRideStatus _statusFromFirestore(String? value) {
    switch (value) {
      case 'accepted':
        return ActiveRideStatus.accepted;
      case 'driver_arriving':
        return ActiveRideStatus.driverArriving;
      case 'arrived':
        return ActiveRideStatus.arrived;
      case 'in_progress':
        return ActiveRideStatus.inProgress;
      case 'completed':
        return ActiveRideStatus.completed;
      default:
        return ActiveRideStatus.accepted;
    }
  }

  ActiveRide _fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ActiveRide(
      bookingId: doc.id,
      clientId: data['clientId'] as String? ?? '',
      clientName: data['clientName'] as String?,
      clientPhone: data['clientPhone'] as String?,
      pickupAddress: data['pickupAddress'] as String? ??
          data['pickup'] as String? ??
          'Adresse inconnue',
      destinationAddress: data['destinationAddress'] as String? ??
          data['destination'] as String? ??
          'Destination inconnue',
      estimatedPrice:
          (data['estimatedPrice'] as num?)?.toDouble() ?? 0.0,
      status: _statusFromFirestore(data['status'] as String?),
      distanceKm: (data['distanceKm'] as num?)?.toDouble(),
      durationMin: (data['durationMin'] as num?)?.toInt(),
      acceptedAt: (data['acceptedAt'] as Timestamp?)?.toDate(),
    );
  }
}
