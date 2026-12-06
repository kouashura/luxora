import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../driver_location_service.dart';

final firebaseFirestoreDriverProvider =
    Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

final driverLocationServiceProvider =
    Provider<DriverLocationService>((ref) {
  final service = DriverLocationService(
    ref.watch(firebaseFirestoreDriverProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});
