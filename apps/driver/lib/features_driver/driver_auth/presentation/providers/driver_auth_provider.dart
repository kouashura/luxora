import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../../core/network/otp_api.dart';

/// Statut du dossier chauffeur.
enum DriverStatus {
  notRegistered,
  otpPending,
  signupPending,
  pendingReview,
  approved,
  rejected,
}

@immutable
class DriverSignupState {
  const DriverSignupState({
    this.status = DriverStatus.notRegistered,
    this.phoneNumber,
    this.verificationId,
    this.fullName,
    this.vehicleModel,
    this.vehiclePlate,
    this.isLoading = false,
    this.error,
  });

  final DriverStatus status;

  /// Contient désormais l'email saisi (nom conservé pour compatibilité).
  final String? phoneNumber;
  final String? verificationId;
  final String? fullName;
  final String? vehicleModel;
  final String? vehiclePlate;
  final bool isLoading;
  final String? error;

  DriverSignupState copyWith({
    DriverStatus? status,
    String? phoneNumber,
    String? verificationId,
    String? fullName,
    String? vehicleModel,
    String? vehiclePlate,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return DriverSignupState(
      status: status ?? this.status,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      verificationId: verificationId ?? this.verificationId,
      fullName: fullName ?? this.fullName,
      vehicleModel: vehicleModel ?? this.vehicleModel,
      vehiclePlate: vehiclePlate ?? this.vehiclePlate,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class DriverSignupNotifier extends StateNotifier<DriverSignupState> {
  DriverSignupNotifier() : super(const DriverSignupState());

  final _api = OtpApi();
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  static final _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  /// Envoie un code à 6 chiffres par email (serveur Render + Resend).
  Future<bool> sendOtp(String email) async {
    final mail = email.trim().toLowerCase();
    state = state.copyWith(isLoading: true, clearError: true);

    if (!_emailRe.hasMatch(mail)) {
      state = state.copyWith(isLoading: false, error: 'Email invalide.');
      return false;
    }

    try {
      await _api.requestCode(mail);
      state = state.copyWith(
        isLoading: false,
        status: DriverStatus.otpPending,
        phoneNumber: mail,
        verificationId: mail,
      );
      return true;
    } on OtpApiException catch (e) {
      state = state.copyWith(isLoading: false, error: _humanize(e));
      return false;
    } catch (_) {
      state = state.copyWith(isLoading: false, error: 'Erreur inattendue.');
      return false;
    }
  }

  /// Vérifie le code, connecte Firebase et prépare drivers/{uid}.
  Future<bool> verifyOtp(String code) async {
    final mail = state.verificationId;
    if (mail == null) {
      state = state.copyWith(error: 'Session expirée. Renvoyez un code.');
      return false;
    }
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final token = await _api.verifyCode(mail, code.trim());
      final cred = await _auth.signInWithCustomToken(token);
      final user = cred.user!;

      final ref = _db.collection('drivers').doc(user.uid);
      final snap = await ref.get();
      final data = snap.data() ?? {};

      await ref.set({
        'uid': user.uid,
        'email': mail,
        if (!snap.exists) 'kycStatus': 'notSubmitted',
        if (!snap.exists) 'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // Reprise du dossier si le chauffeur s'était déjà inscrit.
      final kyc = data['kycStatus'] as String?;
      final next = kyc == 'approved'
          ? DriverStatus.approved
          : kyc == 'rejected'
              ? DriverStatus.rejected
              : kyc == 'pendingReview'
                  ? DriverStatus.pendingReview
                  : DriverStatus.signupPending;

      state = state.copyWith(
        isLoading: false,
        status: next,
        fullName: data['fullName'] as String?,
      );
      return true;
    } on OtpApiException catch (e) {
      state = state.copyWith(isLoading: false, error: _humanize(e));
      return false;
    } on FirebaseAuthException catch (e) {
      state = state.copyWith(
          isLoading: false, error: 'Connexion impossible (${e.code}).');
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Erreur : $e');
      return false;
    }
  }

  /// Enregistre nom + véhicule dans drivers/{uid}.
  Future<bool> submitSignup({
    required String fullName,
    required String vehicleModel,
    required String vehiclePlate,
    required String phoneNumber,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);

    if (fullName.trim().isEmpty ||
        vehicleModel.trim().isEmpty ||
        vehiclePlate.trim().isEmpty) {
      state = state.copyWith(
          isLoading: false, error: 'Tous les champs sont requis.');
      return false;
    }

    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      state = state.copyWith(
          isLoading: false, error: 'Session expirée. Reconnectez-vous.');
      return false;
    }

    try {
      await _db.collection('drivers').doc(user.uid).set({
        'fullName': fullName.trim(),
        'vehicleModel': vehicleModel.trim(),
        'vehiclePlate': vehiclePlate.trim(),
        'phoneNumber': phoneNumber.trim(),
      }, SetOptions(merge: true));

      state = state.copyWith(
        isLoading: false,
        status: DriverStatus.pendingReview,
        fullName: fullName,
        vehicleModel: vehicleModel,
        vehiclePlate: vehiclePlate,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Erreur : $e');
      return false;
    }
  }

  /// Déconnexion complète (Firebase + Supabase).
  Future<void> signOut() async {
    try {
      await sb.Supabase.instance.client.auth.signOut();
    } catch (_) {}
    await _auth.signOut();
    state = const DriverSignupState();
  }

  void reset() => state = const DriverSignupState();

  String _humanize(OtpApiException e) {
    switch (e.code) {
      case 'invalid_email':
        return 'Email invalide.';
      case 'wrong_code':
        return 'Code incorrect.';
      case 'expired':
        return 'Code expiré. Demandez-en un nouveau.';
      case 'too_soon':
        return 'Patientez ${e.retryAfter ?? 60} s avant de redemander un code.';
      case 'too_many':
        return 'Trop de demandes. Réessayez dans une heure.';
      case 'too_many_attempts':
        return 'Trop d\'essais. Demandez un nouveau code.';
      case 'send_failed':
        return 'Envoi de l\'email impossible. Réessayez.';
      case 'network':
        return 'Réseau lent ou indisponible. Le serveur peut mettre 1 minute à se réveiller, réessayez.';
      case 'not_configured':
        return 'OTP_API_URL manquant : lancez l\'app avec --dart-define.';
      default:
        return 'Erreur serveur (${e.code}).';
    }
  }
}

final driverSignupProvider =
    StateNotifierProvider<DriverSignupNotifier, DriverSignupState>((ref) {
  return DriverSignupNotifier();
});
