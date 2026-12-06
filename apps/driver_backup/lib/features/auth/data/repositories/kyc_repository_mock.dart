import 'dart:io';

import '../../domain/entities/kyc_document.dart';
import '../../domain/repositories/kyc_repository.dart';

/// Implémentation locale du KYC (fallback offline).
class KycRepositoryMock implements KycRepository {
  final _documents = <KycDocument>[];

  @override
  Future<KycDocument> uploadDocument({
    required KycDocumentType type,
    required File file,
    void Function(double progress)? onProgress,
  }) async {
    // Simule un upload progressif.
    for (var i = 0; i <= 10; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      onProgress?.call(i / 10);
    }

    final doc = KycDocument(
      type: type,
      fileName: file.path.split('/').last,
      uploadedAt: DateTime.now(),
    );

    _documents.removeWhere((d) => d.type == type);
    _documents.add(doc);
    return doc;
  }

  @override
  Future<void> deleteDocument(KycDocumentType type) async {
    _documents.removeWhere((d) => d.type == type);
  }

  @override
  Future<List<KycDocument>> fetchDocuments() async =>
      List.unmodifiable(_documents);

  @override
  Future<KycSubmission> submit() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    return KycSubmission(
      documents: List.unmodifiable(_documents),
      status: KycStatus.pendingReview,
      submittedAt: DateTime.now(),
    );
  }
}
