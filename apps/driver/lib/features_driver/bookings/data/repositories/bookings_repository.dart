import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/booking_detail.dart';
import '../../domain/entities/driver_booking.dart';

class BookingsRepository {
  BookingsRepository(this._firestore);

  final FirebaseFirestore _firestore;

  /// Stream des courses du chauffeur, filtrées par période.
  Stream<List<DriverBooking>> watchBookings({
    required String driverId,
    required BookingsPeriod period,
  }) {
    final now = DateTime.now();
    final start = _startDate(period, now);

    // Requête simplifiée : driverId + status (index existant)
    final query = _firestore
        .collection('bookings')
        .where('driverId', isEqualTo: driverId)
        .where('status', isEqualTo: 'completed')
        .limit(100);

    return query.snapshots().map((snap) {
      final list = snap.docs.map(_fromDoc).toList();
      // Tri côté client
      list.sort((a, b) => b.completedAt.compareTo(a.completedAt));
      // Filtre période côté client
      if (start == null) return list;
      return list
          .where((b) => b.completedAt.isAfter(start))
          .toList();
    });
  }

  DateTime? _startDate(BookingsPeriod period, DateTime now) {
    switch (period) {
      case BookingsPeriod.today:
        return DateTime(now.year, now.month, now.day);
      case BookingsPeriod.week:
        return DateTime(now.year, now.month, now.day)
            .subtract(Duration(days: now.weekday - 1));
      case BookingsPeriod.month:
        return DateTime(now.year, now.month, 1);
      case BookingsPeriod.all:
        return null;
    }
  }

  /// Récupère le détail d'une course.
  Future<BookingDetail?> getBookingDetail(String bookingId) async {
    final snap =
        await _firestore.collection('bookings').doc(bookingId).get();
    if (!snap.exists) return null;
    final data = snap.data() ?? {};
    return BookingDetail(
      booking: _fromDoc(snap),
      clientRating: (data['clientRating'] as num?)?.toDouble(),
      clientComment: data['clientComment'] as String?,
      invoiceUrl: data['invoiceUrl'] as String?,
      paymentMethod: data['paymentMethod'] as String? ?? 'Carte',
      incidentReported: data['incidentReported'] as bool? ?? false,
    );
  }

  /// Note le client après une course.
  Future<void> rateClient({
    required String bookingId,
    required double rating,
    String? comment,
  }) async {
    await _firestore.collection('bookings').doc(bookingId).update({
      'clientRating': rating,
      if (comment != null) 'clientComment': comment,
      'ratedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Signale un incident.
  Future<void> reportIncident({
    required String bookingId,
    required String reason,
    String? details,
  }) async {
    await _firestore.collection('bookings').doc(bookingId).update({
      'incidentReported': true,
      'incidentReason': reason,
      if (details != null) 'incidentDetails': details,
      'incidentReportedAt': FieldValue.serverTimestamp(),
    });
  }

  DriverBooking _fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final gross = (data['estimatedPrice'] as num?)?.toDouble() ?? 0;
    final commissionRate =
        (data['commissionRate'] as num?)?.toDouble() ?? 0.15;

    return DriverBooking(
      id: doc.id,
      clientName: data['clientName'] as String? ?? 'Client',
      pickupAddress: data['pickupAddress'] as String? ??
          data['pickup'] as String? ??
          '—',
      destinationAddress: data['destinationAddress'] as String? ??
          data['destination'] as String? ??
          '—',
      grossAmount: gross,
      commission: gross * commissionRate,
      netAmount: gross * (1 - commissionRate),
      status: _statusFromFirestore(data['status'] as String?),
      completedAt:
          (data['completedAt'] as Timestamp?)?.toDate() ??
              (data['createdAt'] as Timestamp?)?.toDate() ??
              DateTime.now(),
      distanceKm: (data['distanceKm'] as num?)?.toDouble(),
      durationMin: (data['durationMin'] as num?)?.toInt(),
      vehicleId: data['vehicleId'] as String?,
    );
  }

  BookingStatus _statusFromFirestore(String? value) {
    switch (value) {
      case 'accepted':
        return BookingStatus.accepted;
      case 'driver_arriving':
        return BookingStatus.driverArriving;
      case 'arrived':
        return BookingStatus.arrived;
      case 'in_progress':
        return BookingStatus.inProgress;
      case 'completed':
        return BookingStatus.completed;
      case 'cancelled':
        return BookingStatus.cancelled;
      default:
        return BookingStatus.completed;
    }
  }
}
