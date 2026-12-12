import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/providers/observability_providers.dart';

import '../../../../core/firebase/firebase_auth_service.dart';
import '../../data/datasources/otp_api.dart';
import '../../data/repositories/mock_auth_repository.dart';
import '../../data/repositories/whatsapp_auth_repository.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';

/// ─────────────────────────────────────────────────────────
/// Flag de configuration : utilise le mock au lieu de Firebase.
///
/// Passe à `false` une fois Firebase Blaze activé.
/// ─────────────────────────────────────────────────────────
const bool useMockAuth = bool.fromEnvironment('MOCK_AUTH');

// ─── Repository (mock actuellement) ───────────────────────
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (useMockAuth) {
    final repo = MockAuthRepository();
    // Initialise la session au démarrage.
    repo.initialize();
    ref.onDispose(repo.dispose);
    return repo;
  }

  return WhatsappAuthRepository(
    authService: FirebaseAuthService(FirebaseAuth.instance),
    firestore: FirebaseFirestore.instance,
  );
});

// ─── Stream de l'utilisateur connecté ─────────────────────
final authStateChangesProvider = StreamProvider<UserEntity?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

// ─── État du flux OTP ─────────────────────────────────────
class OtpFlowState {
  const OtpFlowState({
    this.verificationId,
    this.phoneNumber,
    this.isLoading = false,
    this.error,
  });

  final String? verificationId;
  final String? phoneNumber;
  final bool isLoading;
  final String? error;

  OtpFlowState copyWith({
    String? verificationId,
    String? phoneNumber,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return OtpFlowState(
      verificationId: verificationId ?? this.verificationId,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class OtpFlowNotifier extends StateNotifier<OtpFlowState> {
  OtpFlowNotifier(this._ref, this._repository) : super(const OtpFlowState());

  final Ref _ref;
  final AuthRepository _repository;

  Future<bool> sendOtp(String phoneNumber) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final id = await _repository.sendOtp(phoneNumber: phoneNumber);
      state = state.copyWith(
        verificationId: id,
        phoneNumber: phoneNumber,
        isLoading: false,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: _humanizeError(e));
      return false;
    }
  }

  Future<bool> verifyOtp(String code) async {
    if (state.verificationId == null) return false;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.verifyOtp(
        verificationId: state.verificationId!,
        code: code,
      );
      await _ref.read(analyticsServiceProvider).logLogin(method: 'phone_otp');
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: _humanizeError(e));
      return false;
    }
  }

  void reset() => state = const OtpFlowState();

  String _humanizeError(Object e) {
    final msg = e.toString();
    if (e is OtpApiException) {
      switch (e.code) {
        case 'wrong_code':
          return 'Code incorrect. Vérifiez et réessayez.';
        case 'expired':
          return 'Code expiré. Demandez un nouveau code.';
        case 'too_many_attempts':
          return "Trop d'essais. Demandez un nouveau code.";
        case 'too_soon':
          return 'Patientez ${e.retryAfter ?? 60} secondes avant de redemander un code.';
        case 'too_many':
          return 'Trop de demandes. Réessayez dans une heure.';
        case 'invalid_email':
          return 'Adresse e-mail invalide.';
        case 'invalid_phone':
          return 'Numéro de téléphone invalide.';
        case 'send_failed':
          return 'Envoi WhatsApp impossible. Réessayez dans un instant.';
        case 'network':
          return 'Connexion impossible. Vérifiez votre réseau.';
        case 'not_configured':
          return 'Service de connexion non configuré.';
        default:
          return 'Une erreur est survenue. Réessayez.';
      }
    }
    if (msg.contains('incorrect')) {
      return 'Code incorrect. Utilisez 123456 pour tester.';
    }
    if (msg.contains('invalide')) {
      return 'Numéro de téléphone invalide.';
    }
    if (msg.contains('Aucun numéro')) {
      return 'Session expirée. Renvoyez un code.';
    }
    return 'Une erreur est survenue. Réessayez.';
  }
}

final otpFlowProvider =
    StateNotifierProvider<OtpFlowNotifier, OtpFlowState>((ref) {
  return OtpFlowNotifier(ref, ref.watch(authRepositoryProvider));
});
