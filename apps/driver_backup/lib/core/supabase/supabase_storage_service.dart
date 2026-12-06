import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Service Supabase Storage centralisé LUXORA Driver.
///
/// Bucket : `kyc-driver` (privé)
/// Structure : `{uid}/{docType}.{ext}`
class SupabaseStorageService {
  SupabaseStorageService(this._client);

  final SupabaseClient _client;

  SupabaseClient get client => _client;

  String? get currentUid => _client.auth.currentUser?.id;

  /// Garantit une session Supabase valide (JWT).
  Future<String> ensureSession() async {
    // ignore: avoid_print
    print('🔐 [KYC-Service] ensureSession START');

    final auth = _client.auth;

    if (auth.currentSession != null) {
      final s = auth.currentSession!;
      // ignore: avoid_print
      print('🔐 [KYC-Service] Session TROUVÉE');
      // ignore: avoid_print
      print('🔐   - expired = ${s.isExpired}');
      // ignore: avoid_print
      print('🔐   - role = ${s.user.role}');
      // ignore: avoid_print
      print('🔐   - isAnonymous = ${s.user.isAnonymous}');
      // ignore: avoid_print
      print('🔐   - token (30 chars) = ${s.accessToken.substring(0, 30)}...');
      // ignore: avoid_print
      print('🔐   - expiresAt = ${s.expiresAt}');

      try {
        await auth.refreshSession();
        // ignore: avoid_print
        print('🔐 [KYC-Service] Refresh OK');
      } catch (e) {
        // ignore: avoid_print
        print('⚠️ [KYC-Service] Refresh échoué: $e');
      }

      final uid = auth.currentUser!.id;
      // ignore: avoid_print
      print('🔐 [KYC-Service] UID final = $uid');
      return uid;
    }

    // ignore: avoid_print
    print('🔐 [KYC-Service] Pas de session → signInAnonymously');
    final res = await auth.signInAnonymously();
    final user = res.user;
    if (user == null) {
      throw StateError('Impossible de créer une session Supabase.');
    }
    // ignore: avoid_print
    print('🔐 [KYC-Service] Nouvelle session → uid=${user.id}');
    return user.id;
  }

  /// Upload un fichier et retourne une Signed URL valide 1h.
  Future<String> uploadKycDocument({
    required String uid,
    required String docType,
    required File file,
    void Function(double progress)? onProgress,
  }) async {
    final sessionUid = await ensureSession();

    // Extrait UNE SEULE FOIS
    final rawName = file.path.split('/').last;
    final ext = rawName.contains('.')
        ? rawName.split('.').last.toLowerCase()
        : 'jpg';

    final path = '$sessionUid/$docType.$ext';

    // ignore: avoid_print
    print('📤 [KYC-Service] Upload → bucket=kyc-driver, path=$path');

    onProgress?.call(0.1);

    final mimeType = ext == 'png'
        ? 'image/png'
        : ext == 'heic'
            ? 'image/heic'
            : 'image/jpeg';

    // ignore: avoid_print
    print('📤 [KYC-Service] content-type = $mimeType');

    try {
      await _client.storage.from('kyc-driver').upload(
            path,
            file,
            fileOptions: FileOptions(
              cacheControl: '3600',
              upsert: true,
              contentType: mimeType,
            ),
          );
      // ignore: avoid_print
      print('✅ [KYC-Service] Upload Supabase OK');
    } catch (e) {
      // ignore: avoid_print
      print('❌ [KYC-Service] Upload FAILED: $e');
      rethrow;
    }

    onProgress?.call(0.95);

    String signedUrl;
    try {
      signedUrl = await _client.storage
          .from('kyc-driver')
          .createSignedUrl(path, 3600);
      // ignore: avoid_print
      print('✅ [KYC-Service] SignedUrl OK');
    } catch (e) {
      // ignore: avoid_print
      print('❌ [KYC-Service] SignedUrl FAILED: $e');
      rethrow;
    }

    onProgress?.call(1.0);

    return signedUrl;
  }

  Future<void> deleteKycDocument({
    required String uid,
    required String docType,
  }) async {
    final sessionUid = await ensureSession();

    final paths = <String>[
      '$sessionUid/$docType.jpg',
      '$sessionUid/$docType.jpeg',
      '$sessionUid/$docType.png',
      '$sessionUid/$docType.heic',
    ];

    try {
      await _client.storage.from('kyc-driver').remove(paths);
    } catch (_) {}
  }

  Future<String?> getSignedUrl({
    required String uid,
    required String docType,
  }) async {
    final sessionUid = await ensureSession();

    for (final ext in ['jpg', 'jpeg', 'png', 'heic']) {
      final path = '$sessionUid/$docType.$ext';
      try {
        return await _client.storage
            .from('kyc-driver')
            .createSignedUrl(path, 3600);
      } catch (_) {
        continue;
      }
    }
    return null;
  }
}
