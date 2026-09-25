import 'dart:io';

import '../entities/kyc_document.dart';

/// Contrat du repository KYC.
abstract class KycRepository {
  /// Upload un document vers Storage et enregistre l'URL dans Firestore.
  Future<KycDocument> uploadDocument({
    required KycDocumentType type,
    required File file,
    void Function(double progress)? onProgress,
  });

  /// Supprime un document (Storage + Firestore).
  Future<void> deleteDocument(KycDocumentType type);

  /// Récupère les documents KYC déjà uploadés.
  Future<List<KycDocument>> fetchDocuments();

  /// Soumet le dossier KYC pour revue.
  Future<KycSubmission> submit();
}
