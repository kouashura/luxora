import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/firebase/providers/firestore_providers.dart';
import '../../data/repositories/profile_repository_firestore.dart';
import '../../domain/entities/user_profile.dart';

// ─── Repository Firestore ────────────────────────────────
final profileRepositoryProvider =
    Provider<ProfileRepositoryFirestore>((ref) {
  return ProfileRepositoryFirestore(
    ref.watch(firestoreServiceProvider),
  );
});

// ─── Stream du profil (temps réel) ───────────────────────
final profileStreamProvider =
    StreamProvider.autoDispose<UserProfile?>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(profileRepositoryProvider).streamProfile(uid);
});

// ─── Profil courant (avec fallback) ──────────────────────
final profileProvider = Provider<UserProfile>((ref) {
  final async = ref.watch(profileStreamProvider);
  return async.maybeWhen(
    data: (profile) => profile ?? _defaultProfile,
    orElse: () => _defaultProfile,
  );
});

const _defaultProfile = UserProfile(
  uid: '',
  phoneNumber: '+225 07 18 14 87 79',
  firstName: 'Kouassi',
  lastName: 'Shura',
  email: 'kouassi@luxora.app',
  memberTier: MemberTier.silver,
);

// ─── Notifier pour mise à jour ───────────────────────────
@immutable
class ProfileUpdateState {
  const ProfileUpdateState({
    this.isSaving = false,
    this.error,
  });

  final bool isSaving;
  final String? error;
}

class ProfileUpdateNotifier extends StateNotifier<ProfileUpdateState> {
  ProfileUpdateNotifier(this._ref) : super(const ProfileUpdateState());

  final Ref _ref;

  Future<bool> update({
    String? firstName,
    String? lastName,
    String? email,
  }) async {
    final uid = _ref.read(firebaseUidProvider);
    if (uid == null) return false;

    state = const ProfileUpdateState(isSaving: true);

    try {
      await _ref.read(profileRepositoryProvider).updateProfile(
            userId: uid,
            firstName: firstName,
            lastName: lastName,
            email: email,
          );
      state = const ProfileUpdateState();
      return true;
    } catch (e) {
      state = ProfileUpdateState(error: e.toString());
      return false;
    }
  }
}

final profileUpdateProvider = StateNotifierProvider<
    ProfileUpdateNotifier, ProfileUpdateState>((ref) {
  return ProfileUpdateNotifier(ref);
});
