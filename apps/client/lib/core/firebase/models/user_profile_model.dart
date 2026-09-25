import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../features/profile/domain/entities/user_profile.dart';

/// Modèle Firestore pour un profil utilisateur.
abstract final class UserProfileModel {
  static UserProfile fromFirestore(
    String uid,
    Map<String, dynamic> data,
  ) {
    return UserProfile(
      uid: uid,
      phoneNumber: data['phoneNumber'] as String? ?? '',
      firstName: data['firstName'] as String?,
      lastName: data['lastName'] as String?,
      email: data['email'] as String?,
      photoUrl: data['photoUrl'] as String?,
      memberTier: _parseTier(data['memberTier'] as String?),
      createdAt: _parseDate(data['createdAt']),
    );
  }

  static Map<String, dynamic> toFirestore(UserProfile profile) {
    return {
      'uid': profile.uid,
      'phoneNumber': profile.phoneNumber,
      'firstName': profile.firstName,
      'lastName': profile.lastName,
      'email': profile.email,
      'photoUrl': profile.photoUrl,
      'memberTier': profile.memberTier.name,
      'createdAt': profile.createdAt != null
          ? Timestamp.fromDate(profile.createdAt!)
          : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static MemberTier _parseTier(String? value) {
    return MemberTier.values.firstWhere(
      (t) => t.name == value,
      orElse: () => MemberTier.silver,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
