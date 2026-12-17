import 'package:cloud_firestore/cloud_firestore.dart';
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
// ─── Numéro de contact saisi par le client (privé) ───────
final contactPhoneProvider = StreamProvider.autoDispose<String>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  return FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .snapshots()
      .map((s) => (s.data()?['contactPhone'] ?? '').toString());
});

String _prettyPhone(String raw) {
  final d = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.length == 13 && d.startsWith('225')) {
    final n = d.substring(3);
    return '+225 ${n.substring(0, 2)} ${n.substring(2, 4)} '
        '${n.substring(4, 6)} ${n.substring(6, 8)} ${n.substring(8)}';
  }
  return raw;
}

final profileProvider = Provider<UserProfile>((ref) {
  final async = ref.watch(profileStreamProvider);
  final base = async.maybeWhen(
    data: (profile) => profile ?? _defaultProfile,
    orElse: () => _defaultProfile,
  );
  final contact = ref.watch(contactPhoneProvider).valueOrNull ?? '';
  return base.copyWith(
    phoneNumber: _prettyPhone(contact.isNotEmpty ? contact : base.phoneNumber),
  );
});

const _defaultProfile = UserProfile(
  uid: '',
  phoneNumber: '',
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

// ─── Document utilisateur brut + complétude du profil ────
final userDocProvider =
    StreamProvider.autoDispose<Map<String, dynamic>>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  return FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .snapshots()
      .map((s) => s.data() ?? <String, dynamic>{});
});

/// Anciens profils fictifs écrits par les premières versions.
bool isFakeProfile(Map<String, dynamic> m) =>
    m['firstName'] == 'Kouassi' &&
    m['lastName'] == 'Shura' &&
    m['email'] == 'kouassi@luxora.app';

String? normalizeCiPhone(String raw) {
  var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.length == 13 && d.startsWith('225')) d = d.substring(3);
  return d.length == 10 ? '+225$d' : null;
}

/// null = inconnu (chargement ou erreur) : on ne bloque personne.
final profileCompleteProvider = Provider<bool?>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return null;
  return ref.watch(userDocProvider).when(
        data: (m) {
          final first = (m['firstName'] ?? '').toString().trim();
          final last = (m['lastName'] ?? '').toString().trim();
          return !isFakeProfile(m) &&
              first.length >= 2 &&
              last.length >= 2 &&
              normalizeCiPhone((m['contactPhone'] ?? '').toString()) != null;
        },
        loading: () => null,
        error: (_, __) => null,
      );
});
