import 'dart:io';

import '../../../../core/firebase/firestore_service.dart';
import '../../../../core/supabase/supabase_storage_service.dart';
import '../../domain/entities/driver_document.dart';

/// Repository KYC chauffeur — Supabase Storage + Firestore.
class DriverKycRepository {
  DriverKycRepository({
    required FirestoreService firestore,
    required SupabaseStorageService storage,
    required String? Function() getFirebaseUid,
  })  : _firestore = firestore,
        _storage = storage,
        _getFirebaseUid = getFirebaseUid;

  final FirestoreService _firestore;
  final SupabaseStorageService _storage;
  final String? Function() _getFirebaseUid;

  String get _fbUid {
    final uid = _getFirebaseUid();
    if (uid == null || uid.isEmpty) {
      throw StateError('Utilisateur Firebase non connecté.');
    }
    return uid;
  }

  /// Upload un document et enregistre les métadonnées dans Firestore.
  Future<DriverDocument> upload({
    required DriverDocumentType type,
    required File file,
    void Function(double progress)? onProgress,
  }) async {
    final fbUid = _fbUid;

    // ignore: avoid_print
    print('📤 [KYC] Upload START — type=${type.name}, file=${file.path}');
    // ignore: avoid_print
    print('📤 [KYC] Firebase UID: $fbUid');

    // 1. Upload Supabase (gère session + JWT + signed url)
    final signedUrl = await _storage.uploadKycDocument(
      uid: _storage.currentUid ?? '',
      docType: type.name,
      file: file,
      onProgress: onProgress,
    );

    // ignore: avoid_print
    print('✅ [KYC] Supabase upload OK — signedUrl=${signedUrl.substring(0, 50)}...');

    // 2. Firestore
    final storagePath = '${_storage.currentUid}/${type.name}';
    await _firestore.setDocument(
      'drivers/$fbUid/documents/${type.name}',
      {
        'type': type.name,
        'fileName': file.path.split('/').last,
        'storagePath': storagePath,
        'signedUrl': signedUrl,
        'uploadedAt': DateTime.now().toIso8601String(),
      },
    );

    // ignore: avoid_print
    print('✅ [KYC] Firestore OK');

    return DriverDocument(
      type: type,
      fileName: file.path.split('/').last,
      uploadedAt: DateTime.now(),
    );
  }

  Future<void> delete(DriverDocumentType type) async {
    final fbUid = _fbUid;
    final sbUid = _storage.currentUid ?? '';

    await _storage.deleteKycDocument(uid: sbUid, docType: type.name);
    await _firestore.deleteDocument(
      'drivers/$fbUid/documents/${type.name}',
    );
  }

  Future<List<DriverDocument>> fetch() async {
    final fbUid = _fbUid;
    final list = await _firestore.getCollection(
      'drivers/$fbUid/documents',
    );

    return list.map((data) {
      final typeName = data['type'] as String? ?? '';
      final type = DriverDocumentType.values.firstWhere(
        (t) => t.name == typeName,
        orElse: () => DriverDocumentType.license,
      );
      return DriverDocument(
        type: type,
        fileName: data['fileName'] as String? ?? '',
        uploadedAt: DateTime.tryParse(
              data['uploadedAt'] as String? ?? '',
            ) ??
            DateTime.now(),
      );
    }).toList();
  }

  Future<void> submit() async {
    final fbUid = _fbUid;
    await _firestore.setDocument(
      'drivers/$fbUid',
      {
        'kycStatus': DriverKycStatus.pendingReview.name,
        'kycSubmittedAt': DateTime.now().toIso8601String(),
      },
    );
  }
}
