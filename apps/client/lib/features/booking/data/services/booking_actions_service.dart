import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/services/pricing_service.dart';

/// Service pour les actions booking : paiement, notation, attente.
class BookingActionsService {
  BookingActionsService(this._firestore);

  final FirebaseFirestore _firestore;

  /// Marque la course comme payée.
  Future<void> markAsPaid(String bookingId) async {
    try {
      await _firestore.collection('bookings').doc(bookingId).update({
        'paid': true,
        'paidAt': FieldValue.serverTimestamp(),
      });
      if (kDebugMode) {
        debugPrint('✅ Booking $bookingId marqué comme payé');
      }
    } catch (e) {
      debugPrint('❌ markAsPaid error: $e');
      rethrow;
    }
  }

  /// Note le chauffeur (1 à 5 étoiles).
  Future<void> rateDriver({
    required String bookingId,
    required int stars,
  }) async {
    if (stars < 1 || stars > 5) {
      throw ArgumentError('stars doit être entre 1 et 5');
    }
    try {
      await _firestore.collection('bookings').doc(bookingId).update({
        'rating': stars,
        'ratedAt': FieldValue.serverTimestamp(),
      });
      if (kDebugMode) {
        debugPrint('✅ Booking $bookingId noté $stars étoiles');
      }
    } catch (e) {
      debugPrint('❌ rateDriver error: $e');
      rethrow;
    }
  }

  /// Frais d'annulation si le client annule maintenant (lecture seule).
  Future<int> previewCancelFee(String bookingId) async {
    final snap = await _firestore.collection('bookings').doc(bookingId).get();
    final d = snap.data() ?? {};
    return const PricingService().cancellationFee(
      status: (d['status'] as String?) ?? 'pending',
      acceptedAt: (d['acceptedAt'] as Timestamp?)?.toDate(),
    );
  }

  /// Annulation par le client : enregistre le motif et les frais annonces.
  Future<void> cancelByClient(String bookingId, String reason, int fee) async {
    await _firestore.collection('bookings').doc(bookingId).update({
      'status': 'cancelled',
      'cancelledBy': 'client',
      'cancelReason': reason,
      'cancellationFee': fee,
      'cancelledAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Démarre le compte de temps d'attente.
  /// Appelé quand le client clique sur "OK, je suis là".
  Future<void> startWaiting(String bookingId) async {
    try {
      await _firestore.collection('bookings').doc(bookingId).update({
        'waitingStartedAt': FieldValue.serverTimestamp(),
        'status': 'waiting',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (kDebugMode) {
        debugPrint('✅ Booking $bookingId : attente démarrée');
      }
    } catch (e) {
      debugPrint('❌ startWaiting error: $e');
      rethrow;
    }
  }
}
