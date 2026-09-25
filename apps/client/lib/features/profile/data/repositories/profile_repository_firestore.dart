import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/error/error_mapper.dart';
import '../../../../core/firebase/firestore_service.dart';
import '../../../../core/firebase/models/user_profile_model.dart';
import '../../domain/entities/user_profile.dart';

/// Repository Profile — Firestore.
class ProfileRepositoryFirestore {
  ProfileRepositoryFirestore(this._firestore);

  final FirestoreService _firestore;

  /// Stream du profil utilisateur (temps réel).
  Stream<UserProfile?> streamProfile(String userId) {
    return _firestore
        .streamDocument('users/$userId')
        .map((data) => data == null
            ? null
            : UserProfileModel.fromFirestore(userId, data),);
  }

  /// Récupère le profil une fois.
  Future<UserProfile?> getProfile(String userId) async {
    try {
      final data = await _firestore.getDocument('users/$userId');
      if (data == null) return null;
      return UserProfileModel.fromFirestore(userId, data);
    } catch (e) {
      throw ErrorMapper.toFailure(e);
    }
  }

  /// Met à jour le profil.
  Future<void> updateProfile({
    required String userId,
    String? firstName,
    String? lastName,
    String? email,
    String? photoUrl,
  }) async {
    try {
      final updates = <String, dynamic>{};
      if (firstName != null) updates['firstName'] = firstName;
      if (lastName != null) updates['lastName'] = lastName;
      if (email != null) updates['email'] = email;
      if (photoUrl != null) updates['photoUrl'] = photoUrl;

      if (updates.isEmpty) return;

      updates['updatedAt'] = FieldValue.serverTimestamp();

      await _firestore.setDocument(
        'users/$userId',
        updates,
        merge: true,
      );
    } catch (e) {
      throw ErrorMapper.toFailure(e);
    }
  }

  /// Crée ou met à jour le profil initial.
  Future<void> ensureProfile({
    required String userId,
    required String phoneNumber,
  }) async {
    try {
      await _firestore.setDocument(
        'users/$userId',
        {
          'uid': userId,
          'phoneNumber': phoneNumber,
          'firstName': 'Kouassi',
          'lastName': 'Shura',
          'email': 'kouassi@luxora.app',
          'memberTier': MemberTier.silver.name,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        merge: true,
      );
    } catch (e) {
      throw ErrorMapper.toFailure(e);
    }
  }
}
