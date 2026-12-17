import 'package:equatable/equatable.dart';

/// Type de document chauffeur.
enum DriverDocumentType {
  license('Permis de conduire'),
  registration('Carte grise'),
  insurance('Assurance véhicule'),
  profilePhoto('Photo de profil'),
  vehiclePhoto('Photo du véhicule');

  const DriverDocumentType(this.label);
  final String label;

  bool get isRequired =>
      this == license ||
      this == registration ||
      this == insurance ||
      this == profilePhoto ||
      this == vehiclePhoto;
}

/// Statut global du dossier KYC chauffeur.
enum DriverKycStatus {
  notStarted,
  inProgress,
  pendingReview,
  approved,
  rejected,
}

/// Un document KYC chauffeur.
class DriverDocument extends Equatable {
  const DriverDocument({
    required this.type,
    required this.fileName,
    required this.uploadedAt,
  });

  final DriverDocumentType type;
  final String fileName;
  final DateTime uploadedAt;

  @override
  List<Object?> get props => [type, fileName, uploadedAt];
}
