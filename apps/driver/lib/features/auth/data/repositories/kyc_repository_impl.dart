import 'dart:io';

import '../../../../core/firebase/firestore_paths.dart';
import '../../../../core/firebase/firestore_service.dart';
import '../../../../core/supabase/supabase_storage_service.dart';
import '../../domain/entities/kyc_document.dart';
import '../../domain/repositories/kyc_repository.dart';

/// Implémentation Firestore + Supabase Storage du KYC.
///
/// - Storage Supabase : bucket `kyc`, path : `{supabaseUid}/{docType}.{ext}`
/// - Firestore : `users/{firebaseUid}/documents/{docType}`
class KycRepositoryImpl implements KycRepository {
  KycRepositoryImpl({
    required FirestoreService firestore,
    required SupabaseStorageService storage,
    required String? Function() getFirebaseUid,
  })  : _firestore = firestore,
        _storage = storage,
        _getFirebaseUid = getFirebaseUid;

  final FirestoreService _firestore;
  final SupabaseStorageService _storage;
  final String? Function() _getFirebaseUid;

  String get _firebaseUid {
    final uid = _getFirebaseUid();
    if (uid == null || uid.isEmpty) {
      throw StateError('Utilisateur Firebase non connecté.');
    }
    return uid;
  }

  String get _supabaseUid {
    final uid = _storage.currentUid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Utilisateur Supabase non connecté.');
    }
    return uid;
  }

  @override
  Future<KycDocument> uploadDocument({
    required KycDocumentType type,
    required File file,
    void Function(double progress)? onProgress,
  }) async {
    final fbUid = _firebaseUid;
    final sbUid = _supabaseUid;
    final fileName = file.path.split('/').last;

    // Upload vers Supabase Storage (path = supabaseUid/...)
    final signedUrl = await _storage.uploadKycDocument(
      uid: sbUid,
      docType: type.name,
      file: file,
      onProgress: onProgress,
    );

    // Enregistre les métadonnées dans Firestore (users/{fbUid}/...)
    await _firestore.setDocument(
      '${FirestorePaths.userDocuments(fbUid)}/${type.name}',
      {
        'type': type.name,
        'fileName': fileName,
        'storagePath': '$sbUid/${type.name}',
        'supabaseUid': sbUid,
        'signedUrl': signedUrl,
        'uploadedAt': DateTime.now().toIso8601String(),
      },
    );

    return KycDocument(
      type: type,
      fileName: fileName,
      uploadedAt: DateTime.now(),
    );
  }

  @override
  Future<void> deleteDocument(KycDocumentType type) async {
    final fbUid = _firebaseUid;
    final sbUid = _supabaseUid;
    await _storage.deleteKycDocument(uid: sbUid, docType: type.name);
    await _firestore.deleteDocument(
      '${FirestorePaths.userDocuments(fbUid)}/${type.name}',
    );
  }

  @override
  Future<List<KycDocument>> fetchDocuments() async {
    final fbUid = _firebaseUid;
    final list = await _firestore.getCollection(
      FirestorePaths.userDocuments(fbUid),
    );

    return list.map((data) {
      final typeName = data['type'] as String? ?? '';
      final type = KycDocumentType.values.firstWhere(
        (t) => t.name == typeName,
        orElse: () => KycDocumentType.idCard,
      );
      return KycDocument(
        type: type,
        fileName: data['fileName'] as String? ?? '',
        uploadedAt: DateTime.tryParse(
              data['uploadedAt'] as String? ?? '',
            ) ??
            DateTime.now(),
      );
    }).toList();
  }

  @override
  Future<KycSubmission> submit() async {
    final fbUid = _firebaseUid;
    final docs = await fetchDocuments();

    await _firestore.setDocument(
      FirestorePaths.user(fbUid),
      {
        'kycStatus': KycStatus.pendingReview.name,
        'kycSubmittedAt': DateTime.now().toIso8601String(),
      },
    );

    return KycSubmission(
      documents: docs,
      status: KycStatus.pendingReview,
      submittedAt: DateTime.now(),
    );
  }
}
