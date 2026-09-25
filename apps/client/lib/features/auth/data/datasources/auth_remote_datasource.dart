import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

/// Source distante d'authentification — Firebase Phone Auth.
///
/// ⚠️ Nécessite le plan Blaze (facturation à l'usage).
/// Tant que Blaze n'est pas activé, `useMockAuth` doit rester à `true`.
class AuthRemoteDataSource {
  AuthRemoteDataSource(this._auth);

  final FirebaseAuth _auth;

  /// Envoie un OTP au numéro [phone] au format international (+225...).
  /// Retourne le `verificationId` à utiliser pour vérifier le code.
  Future<String> sendOtp({required String phone}) async {
    final completer = Completer<String>();

    await _auth.verifyPhoneNumber(
      phoneNumber: phone,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (PhoneAuthCredential credential) async {
        // Android uniquement : auto-récupération du SMS.
        try {
          await _auth.signInWithCredential(credential);
          if (!completer.isCompleted) {
            completer.completeError(
              StateError('Auto-signin (non attendu ici)'),
            );
          }
        } catch (e) {
          if (!completer.isCompleted) {
            completer.completeError(e);
          }
        }
      },
      verificationFailed: (FirebaseAuthException e) {
        if (!completer.isCompleted) {
          completer.completeError(_mapFirebaseError(e));
        }
      },
      codeSent: (String verificationId, int? resendToken) {
        if (!completer.isCompleted) {
          completer.complete(verificationId);
        }
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        if (!completer.isCompleted) {
          completer.completeError(
            TimeoutException('Délai OTP dépassé. Renvoyez un code.'),
          );
        }
      },
    );

    return completer.future;
  }

  /// Vérifie le code OTP et connecte l'utilisateur.
  Future<UserCredential> verifyOtp({
    required String verificationId,
    required String code,
  }) async {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: code,
    );
    return _auth.signInWithCredential(credential);
  }

  Future<void> signOut() => _auth.signOut();

  String _mapFirebaseError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-phone-number':
        return 'Numéro invalide.';
      case 'too-many-requests':
        return 'Trop de tentatives. Réessayez plus tard.';
      case 'quota-exceeded':
        return 'Quota SMS dépassé. Réessayez demain.';
      case 'invalid-verification-code':
        return 'Code incorrect.';
      case 'session-expired':
        return 'Session expirée. Renvoyez un code.';
      default:
        return e.message ?? 'Erreur d\'authentification.';
    }
  }
}
