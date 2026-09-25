import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

/// Service Firebase Storage centralisé LUXORA.
class StorageService {
  StorageService(this._storage);

  final FirebaseStorage _storage;

  FirebaseStorage get instance => _storage;

  /// Upload un fichier vers [path] et retourne l'URL de téléchargement.
  Future<String> uploadFile({
    required String path,
    required File file,
    void Function(double progress)? onProgress,
  }) async {
    final ref = _storage.ref(path);
    final task = ref.putFile(file);

    if (onProgress != null) {
      task.snapshotEvents.listen((snapshot) {
        if (snapshot.totalBytes > 0) {
          onProgress(snapshot.bytesTransferred / snapshot.totalBytes);
        }
      });
    }

    final snapshot = await task;
    return snapshot.ref.getDownloadURL();
  }

  /// Upload depuis des bytes.
  Future<String> uploadBytes({
    required String path,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
    void Function(double progress)? onProgress,
  }) async {
    final ref = _storage.ref(path);
    final task = ref.putData(
      bytes,
      SettableMetadata(contentType: contentType),
    );

    if (onProgress != null) {
      task.snapshotEvents.listen((snapshot) {
        if (snapshot.totalBytes > 0) {
          onProgress(snapshot.bytesTransferred / snapshot.totalBytes);
        }
      });
    }

    final snapshot = await task;
    return snapshot.ref.getDownloadURL();
  }

  Future<void> deleteFile(String path) async {
    try {
      await _storage.ref(path).delete();
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') rethrow;
    }
  }

  Future<String?> getDownloadUrl(String path) async {
    try {
      return await _storage.ref(path).getDownloadURL();
    } catch (_) {
      return null;
    }
  }
}
