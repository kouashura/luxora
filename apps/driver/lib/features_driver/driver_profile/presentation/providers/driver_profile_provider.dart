import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../driver_home/presentation/providers/driver_status_provider.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../driver_auth/presentation/providers/driver_auth_provider.dart';
import '../../../../core/services/providers/driver_location_providers.dart';
import '../../data/repositories/driver_profile_repository.dart';
import '../../domain/entities/driver_profile.dart';

// ─── Repository ────────────────────────────────────────
final driverProfileRepositoryProvider =
    Provider<DriverProfileRepository>((ref) {
  return DriverProfileRepository(
    ref.watch(firebaseFirestoreDriverProvider),
  );
});

// ─── Stream du profil ──────────────────────────────────
final driverProfileProvider =
    StreamProvider.autoDispose<DriverProfile?>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(driverProfileRepositoryProvider).watchProfile(uid);
});

// ─── Actions ───────────────────────────────────────────
@immutable
class ProfileActionState {
  const ProfileActionState({this.isLoading = false, this.error});

  final bool isLoading;
  final String? error;
}

class ProfileActionNotifier extends StateNotifier<ProfileActionState> {
  ProfileActionNotifier(this._ref) : super(const ProfileActionState());

  final Ref _ref;

  Future<bool> update({
    String? firstName,
    String? lastName,
    String? email,
    String? vehicleModel,
    String? vehiclePlate,
    String? vehicleBrand,
    String? vehicleColor,
    List<String>? languages,
  }) async {
    final uid = _ref.read(firebaseUidProvider);
    if (uid == null) return false;

    state = const ProfileActionState(isLoading: true);

    try {
      await _ref.read(driverProfileRepositoryProvider).updateProfile(
            uid: uid,
            firstName: firstName,
            lastName: lastName,
            email: email,
            vehicleModel: vehicleModel,
            vehiclePlate: vehiclePlate,
            vehicleBrand: vehicleBrand,
            vehicleColor: vehicleColor,
            languages: languages,
          );
      state = const ProfileActionState();
      return true;
    } catch (e) {
      state = ProfileActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> signOut() async {
    final uid = _ref.read(firebaseUidProvider);

    state = const ProfileActionState(isLoading: true);
    try {
      // Arrête le suivi GPS et le battement de position, puis passe hors ligne.
      try {
        await _ref.read(driverStatusProvider.notifier).goOffline();
      } catch (_) {}
      if (uid != null) {
        try {
          await _ref.read(driverProfileRepositoryProvider).setOffline(uid);
        } catch (_) {}
      }
      await _ref.read(driverSignupProvider.notifier).signOut();
      state = const ProfileActionState();
      return true;
    } catch (e) {
      state = ProfileActionState(error: e.toString());
      return false;
    }
  }
}

final profileActionProvider =
    StateNotifierProvider<ProfileActionNotifier, ProfileActionState>((ref) {
  return ProfileActionNotifier(ref);
});
