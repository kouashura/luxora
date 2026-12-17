import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Étape du parcours chauffeur, calculée à partir de drivers/{uid}.
enum DriverStage {
  unknown,
  signedOut,
  onboarding,
  kyc,
  pending,
  approved,
  disabled,
}

String? normalizeCiPhone(String raw) {
  var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.length == 13 && d.startsWith('225')) d = d.substring(3);
  return d.length == 10 ? '+225$d' : null;
}

bool _len(Map<String, dynamic> d, String k, int min) =>
    (d[k] ?? '').toString().trim().length >= min;

bool _date(Map<String, dynamic> d, String k) =>
    DateTime.tryParse((d[k] ?? '').toString()) != null;

bool driverIdentityComplete(Map<String, dynamic> d) =>
    _len(d, 'firstName', 2) &&
    _len(d, 'lastName', 2) &&
    _date(d, 'birthDate') &&
    normalizeCiPhone((d['phoneNumber'] ?? '').toString()) != null &&
    _len(d, 'city', 2) &&
    _len(d, 'licenseNumber', 5) &&
    _date(d, 'licenseExpiry') &&
    _len(d, 'emergencyContactName', 2) &&
    normalizeCiPhone((d['emergencyContactPhone'] ?? '').toString()) != null;

bool driverVehicleComplete(Map<String, dynamic> d) =>
    _len(d, 'vehicleBrand', 2) &&
    _len(d, 'vehicleModel', 1) &&
    d['vehicleYear'] is int &&
    _len(d, 'vehicleColor', 3) &&
    _len(d, 'vehiclePlate', 5) &&
    d['vehicleSeats'] is int &&
    _len(d, 'vehicleCategoryRequested', 3);

final _authUserProvider = StreamProvider<User?>(
  (ref) => FirebaseAuth.instance.authStateChanges(),
);

final driverDocStreamProvider =
    StreamProvider<Map<String, dynamic>?>((ref) {
  final user = ref.watch(_authUserProvider).valueOrNull;
  if (user == null || user.isAnonymous) return Stream.value(null);
  return FirebaseFirestore.instance
      .collection('drivers')
      .doc(user.uid)
      .snapshots()
      .map((s) => s.data() ?? <String, dynamic>{});
});

DriverStage _stageOf(Map<String, dynamic> d) {
  if (d['deleted'] == true) return DriverStage.disabled;
  final kyc = d['kycStatus'];
  if (kyc == 'approved') return DriverStage.approved;
  if (kyc == 'pendingReview') return DriverStage.pending;
  if (!driverIdentityComplete(d) || !driverVehicleComplete(d)) {
    return DriverStage.onboarding;
  }
  return DriverStage.kyc;
}

final driverStageProvider = Provider<DriverStage>((ref) {
  final auth = ref.watch(_authUserProvider);
  if (auth.isLoading) return DriverStage.unknown;
  final user = auth.valueOrNull;
  if (user == null || user.isAnonymous) return DriverStage.signedOut;
  return ref.watch(driverDocStreamProvider).when(
        data: (d) => d == null ? DriverStage.unknown : _stageOf(d),
        loading: () => DriverStage.unknown,
        error: (_, __) => DriverStage.unknown,
      );
});
