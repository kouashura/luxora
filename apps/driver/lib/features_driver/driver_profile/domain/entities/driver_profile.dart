import 'package:equatable/equatable.dart';

/// Profil complet d'un chauffeur.
class DriverProfile extends Equatable {
  const DriverProfile({
    required this.uid,
    required this.firstName,
    required this.lastName,
    required this.phoneNumber,
    this.email,
    this.photoUrl,
    this.rating = 5.0,
    this.tripCount = 0,
    this.yearsOfService = 0,
    this.vehicleModel,
    this.vehiclePlate,
    this.vehicleBrand,
    this.vehicleColor,
    this.vehiclePhotoUrl,
    this.isOnline = false,
    this.kycStatus = 'pending',
    this.memberTier = 'bronze',
    this.languages = const ['Français'],
    this.createdAt,
  });

  final String uid;
  final String firstName;
  final String lastName;
  final String phoneNumber;
  final String? email;
  final String? photoUrl;
  final double rating;
  final int tripCount;
  final int yearsOfService;
  final String? vehicleModel;
  final String? vehiclePlate;
  final String? vehicleBrand;
  final String? vehicleColor;
  final String? vehiclePhotoUrl;
  final bool isOnline;
  final String kycStatus;
  final String memberTier;
  final List<String> languages;
  final DateTime? createdAt;

  String get displayName => '$firstName $lastName'.trim();

  String get initials {
    final f = firstName.isNotEmpty ? firstName[0] : '';
    final l = lastName.isNotEmpty ? lastName[0] : '';
    return '$f$l'.toUpperCase();
  }

  @override
  List<Object?> get props => [
        uid,
        firstName,
        lastName,
        phoneNumber,
        rating,
        tripCount,
        isOnline,
        kycStatus,
      ];
}
