import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/driver_profile.dart';

class DriverProfileRepository {
  DriverProfileRepository(this._firestore);

  final FirebaseFirestore _firestore;

  /// Stream du profil chauffeur.
  Stream<DriverProfile?> watchProfile(String uid) {
    return _firestore
        .collection('drivers')
        .doc(uid)
        .snapshots()
        .map((snap) {
      if (!snap.exists) return null;
      return _fromDoc(uid, snap.data() ?? {});
    });
  }

  /// Récupère le profil une fois.
  Future<DriverProfile?> getProfile(String uid) async {
    final snap = await _firestore.collection('drivers').doc(uid).get();
    if (!snap.exists) return null;
    return _fromDoc(uid, snap.data() ?? {});
  }

  /// Met à jour le profil.
  Future<void> updateProfile({
    required String uid,
    String? firstName,
    String? lastName,
    String? email,
    String? vehicleModel,
    String? vehiclePlate,
    String? vehicleBrand,
    String? vehicleColor,
    List<String>? languages,
  }) async {
    await _firestore.collection('drivers').doc(uid).set(
      {
        if (firstName != null) 'firstName': firstName,
        if (lastName != null) 'lastName': lastName,
        if (email != null) 'email': email,
        if (vehicleModel != null) 'vehicleModel': vehicleModel,
        if (vehiclePlate != null) 'vehiclePlate': vehiclePlate,
        if (vehicleBrand != null) 'vehicleBrand': vehicleBrand,
        if (vehicleColor != null) 'vehicleColor': vehicleColor,
        if (languages != null) 'languages': languages,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// Déconnexion (mise hors ligne).
  Future<void> setOffline(String uid) async {
    await _firestore.collection('drivers').doc(uid).set(
      {
        'isOnline': false,
        'status': 'offDuty',
        'offlineAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  DriverProfile _fromDoc(String uid, Map<String, dynamic> data) {
    return DriverProfile(
      uid: uid,
      firstName: data['firstName'] as String? ?? 'Chauffeur',
      lastName: data['lastName'] as String? ?? '',
      phoneNumber: data['phoneNumber'] as String? ?? '',
      email: data['email'] as String?,
      photoUrl: data['photoUrl'] as String?,
      rating: (data['rating'] as num?)?.toDouble() ?? 5.0,
      tripCount: (data['tripCount'] as int?) ?? 0,
      yearsOfService: (data['yearsOfService'] as int?) ?? 0,
      vehicleModel: data['vehicleModel'] as String?,
      vehiclePlate: data['vehiclePlate'] as String?,
      vehicleBrand: data['vehicleBrand'] as String?,
      vehicleColor: data['vehicleColor'] as String?,
      vehiclePhotoUrl: data['vehiclePhotoUrl'] as String?,
      isOnline: data['isOnline'] as bool? ?? false,
      kycStatus: data['kycStatus'] as String? ?? 'pending',
      memberTier: data['memberTier'] as String? ?? 'bronze',
      languages: (data['languages'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const ['Français'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
