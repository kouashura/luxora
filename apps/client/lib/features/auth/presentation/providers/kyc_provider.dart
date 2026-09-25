import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/providers/observability_providers.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/firebase/providers/firestore_providers.dart';
import '../../../../core/supabase/providers/supabase_providers.dart';
import '../../data/repositories/kyc_repository_impl.dart';
import '../../data/repositories/kyc_repository_mock.dart';
import '../../domain/entities/kyc_document.dart';
import '../../domain/repositories/kyc_repository.dart';

// ─── Flag mock / Firebase ──────────────────────────────
const bool useMockKyc = false;

// ─── Repository ────────────────────────────────────────
final kycRepositoryProvider = Provider<KycRepository>((ref) {
  if (useMockKyc) return KycRepositoryMock();
  return KycRepositoryImpl(
    firestore: ref.watch(firestoreServiceProvider),
    storage: ref.watch(supabaseStorageServiceProvider),
    getFirebaseUid: () => ref.read(firebaseUidProvider),
  );
});

// ─── État ──────────────────────────────────────────────
@immutable
class KycState {
  const KycState({
    this.documents = const [],
    this.uploadingProgress = const {},
    this.status = KycStatus.notStarted,
    this.isSubmitting = false,
    this.error,
    this.submittedAt,
  });

  final List<KycDocument> documents;

  /// type.name → 0.0..1.0 pendant l'upload.
  final Map<String, double> uploadingProgress;

  final KycStatus status;
  final bool isSubmitting;
  final String? error;
  final DateTime? submittedAt;

  KycState copyWith({
    List<KycDocument>? documents,
    Map<String, double>? uploadingProgress,
    KycStatus? status,
    bool? isSubmitting,
    String? error,
    DateTime? submittedAt,
    bool clearError = false,
  }) {
    return KycState(
      documents: documents ?? this.documents,
      uploadingProgress: uploadingProgress ?? this.uploadingProgress,
      status: status ?? this.status,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      error: clearError ? null : (error ?? this.error),
      submittedAt: submittedAt ?? this.submittedAt,
    );
  }

  bool hasDocument(KycDocumentType type) =>
      documents.any((d) => d.type == type);

  bool isUploading(KycDocumentType type) =>
      uploadingProgress.containsKey(type.name);

  double? progressFor(KycDocumentType type) => uploadingProgress[type.name];

  bool get isComplete =>
      hasDocument(KycDocumentType.idCard) &&
      hasDocument(KycDocumentType.selfie);

  double get progress {
    final required = [KycDocumentType.idCard, KycDocumentType.selfie];
    final done = required.where(hasDocument).length;
    return done / required.length;
  }
}

// ─── Notifier ──────────────────────────────────────────
class KycNotifier extends StateNotifier<KycState> {
  KycNotifier(this._ref, this._repo, this._picker) : super(const KycState());

  final Ref _ref;
  final KycRepository _repo;
  final ImagePicker _picker;

  /// Ouvre la galerie / caméra, upload le fichier.
  Future<void> pickAndUpload(KycDocumentType type) async {
    try {
      final source = type == KycDocumentType.selfie
          ? ImageSource.camera
          : ImageSource.gallery;

      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1920,
      );
      if (picked == null) return;

      final file = File(picked.path);

      state = state.copyWith(
        uploadingProgress: {
          ...state.uploadingProgress,
          type.name: 0.0,
        },
        clearError: true,
      );

      final doc = await _repo.uploadDocument(
        type: type,
        file: file,
        onProgress: (p) {
          state = state.copyWith(
            uploadingProgress: {
              ...state.uploadingProgress,
              type.name: p,
            },
          );
        },
      );

      final docs = state.documents.where((d) => d.type != type).toList()
        ..add(doc);
      final progress = Map<String, double>.from(state.uploadingProgress)
        ..remove(type.name);

      state = state.copyWith(
        documents: docs,
        uploadingProgress: progress,
        status: KycStatus.inProgress,
      );
    } catch (e) {
      final progress = Map<String, double>.from(state.uploadingProgress)
        ..remove(type.name);
      state = state.copyWith(
        uploadingProgress: progress,
        error: 'Upload échoué : $e',
      );
    }
  }

  Future<void> removeDocument(KycDocumentType type) async {
    try {
      await _repo.deleteDocument(type);
      state = state.copyWith(
        documents: state.documents.where((d) => d.type != type).toList(),
        status: KycStatus.inProgress,
      );
    } catch (e) {
      state = state.copyWith(error: 'Suppression échouée : $e');
    }
  }

  Future<bool> submit() async {
    if (!state.isComplete) {
      state = state.copyWith(
        error: 'Veuillez fournir la carte d\'identité et le selfie.',
      );
      return false;
    }
    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      final submission = await _repo.submit();
      await _ref.read(analyticsServiceProvider).logKycSubmitted();
      state = state.copyWith(
        isSubmitting: false,
        status: submission.status,
        submittedAt: submission.submittedAt,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        error: 'Soumission échouée : $e',
      );
      return false;
    }
  }

  void reset() => state = const KycState();
}

// ─── Providers ─────────────────────────────────────────
final imagePickerProvider = Provider<ImagePicker>((ref) {
  return ImagePicker();
});

final kycProvider = StateNotifierProvider<KycNotifier, KycState>((ref) {
  return KycNotifier(
    ref,
    ref.watch(kycRepositoryProvider),
    ref.watch(imagePickerProvider),
  );
});
