import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Service pour les actions post-course : paiement, notation.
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
}
