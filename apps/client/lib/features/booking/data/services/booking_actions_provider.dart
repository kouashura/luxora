import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'booking_actions_service.dart';

/// Provider du service d'actions booking (paiement, notation).
final bookingActionsServiceProvider = Provider<BookingActionsService>((ref) {
  return BookingActionsService(FirebaseFirestore.instance);
});
