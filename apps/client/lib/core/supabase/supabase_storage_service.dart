import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Service Supabase Storage centralisé LUXORA.
///
/// Bucket : `kyc` (privé)
/// Structure : `{uid}/{docType}.{ext}`
/// `uid` = Supabase auth uid (anonyme).
class SupabaseStorageService {
  SupabaseStorageService(this._client);

  final SupabaseClient _client;

  SupabaseClient get client => _client;

  /// Récupère l'UID Supabase (anonyme).
  String? get currentUid => _client.auth.currentUser?.id;

  /// Upload un fichier et retourne une Signed URL valide 1h.
  Future<String> uploadKycDocument({
    required String uid,
    required String docType,
    required File file,
    void Function(double progress)? onProgress,
  }) async {
    final ext = file.path.split('.').last.toLowerCase();
    final path = '$uid/$docType.$ext';

    onProgress?.call(0.1);

    final uploadFuture = _client.storage.from('kyc').upload(
          path,
          file,
          fileOptions: const FileOptions(
            cacheControl: '3600',
            upsert: true,
          ),
        );

    // Simulation de progression (Supabase Flutter n'expose pas onProgress).
    for (var i = 2; i <= 8; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      onProgress?.call(i / 10);
    }

    await uploadFuture;
    onProgress?.call(0.95);

    final signedUrl = await _client.storage
        .from('kyc')
        .createSignedUrl(path, 3600);

    onProgress?.call(1.0);

    return signedUrl;
  }

  Future<void> deleteKycDocument({
    required String uid,
    required String docType,
  }) async {
    final paths = <String>[
      '$uid/$docType.jpg',
      '$uid/$docType.jpeg',
      '$uid/$docType.png',
      '$uid/$docType.heic',
    ];
    try {
      await _client.storage.from('kyc').remove(paths);
    } catch (_) {
      // Ignore : fichier déjà absent
    }
  }

  Future<String?> getSignedUrl({
    required String uid,
    required String docType,
  }) async {
    for (final ext in ['jpg', 'jpeg', 'png', 'heic']) {
      final path = '$uid/$docType.$ext';
      try {
        return await _client.storage
            .from('kyc')
            .createSignedUrl(path, 3600);
      } catch (_) {
        continue;
      }
    }
    return null;
  }
}
