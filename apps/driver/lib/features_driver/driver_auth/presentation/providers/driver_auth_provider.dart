import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  Future<bool> sendOtp(String phone) async {
    state = state.copyWith(isLoading: true, clearError: true);
    await Future<void>.delayed(const Duration(milliseconds: 600));

    if (!phone.startsWith('+') || phone.length < 8) {
      state = state.copyWith(
        isLoading: false,
        error: 'Numéro invalide. Format : +225…',
      );
      return false;
    }

    state = state.copyWith(
      isLoading: false,
      status: DriverStatus.otpPending,
      phoneNumber: phone,
      verificationId: 'mock_${DateTime.now().millisecondsSinceEpoch}',
    );
    return true;
  }

  Future<bool> verifyOtp(String code) async {
    state = state.copyWith(isLoading: true, clearError: true);
    await Future<void>.delayed(const Duration(milliseconds: 600));

    if (code != '123456') {
      state = state.copyWith(
        isLoading: false,
        error: 'Code incorrect. Utilisez 123456.',
      );
      return false;
    }

    state = state.copyWith(
      isLoading: false,
      status: DriverStatus.signupPending,
    );
    return true;
  }

  Future<bool> submitSignup({
    required String fullName,
    required String vehicleModel,
    required String vehiclePlate,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    await Future<void>.delayed(const Duration(milliseconds: 800));

    if (fullName.trim().isEmpty ||
        vehicleModel.trim().isEmpty ||
        vehiclePlate.trim().isEmpty) {
      state = state.copyWith(
        isLoading: false,
        error: 'Tous les champs sont requis.',
      );
      return false;
    }

    state = state.copyWith(
      isLoading: false,
      status: DriverStatus.pendingReview,
      fullName: fullName,
      vehicleModel: vehicleModel,
      vehiclePlate: vehiclePlate,
    );
    return true;
  }

  void reset() => state = const DriverSignupState();
}

final driverSignupProvider =
    StateNotifierProvider<DriverSignupNotifier, DriverSignupState>((ref) {
  return DriverSignupNotifier();
});
