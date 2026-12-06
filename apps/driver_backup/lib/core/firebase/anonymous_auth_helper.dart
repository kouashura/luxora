import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Helper qui garantit qu'un utilisateur Firebase anonyme est connecté.
///
/// Utilisé en complément du mock auth pour permettre les writes Firestore.
abstract final class AnonymousAuthHelper {
  static bool _initialized = false;

  /// S'assure qu'un utilisateur Firebase (anonyme) est connecté.
  static Future<User?> ensureSignedIn() async {
    final auth = FirebaseAuth.instance;

    // Déjà connecté
    if (auth.currentUser != null) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('✅ [Auth] Déjà connecté : ${auth.currentUser!.uid}');
      }
      return auth.currentUser;
    }

    if (_initialized) return auth.currentUser;

    try {
      final credential = await auth.signInAnonymously();
      _initialized = true;
      if (kDebugMode) {
        // ignore: avoid_print
        print('═══════════════════════════════════════════════');
        // ignore: avoid_print
        print('✅ [Auth] Anonyme : ${credential.user?.uid}');
        // ignore: avoid_print
        print('═══════════════════════════════════════════════');
      }
      return credential.user;
    } catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('❌ [Auth] Erreur anonyme : $e');
      }
      return null;
    }
  }

  /// Déconnecte l'utilisateur Firebase.
  static Future<void> signOut() async {
    await FirebaseAuth.instance.signOut();
    _initialized = false;
  }
}
