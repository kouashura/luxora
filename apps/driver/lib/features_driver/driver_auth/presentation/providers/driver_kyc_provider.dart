import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/firebase/providers/firestore_providers.dart';
import '../../../../core/supabase/providers/supabase_providers.dart';
import '../../data/repositories/driver_kyc_repository.dart';
import '../../domain/entities/driver_document.dart';

// ─── Repository ────────────────────────────────────────
final driverKycRepositoryProvider = Provider<DriverKycRepository>((ref) {
  return DriverKycRepository(
    firestore: ref.watch(firestoreServiceProvider),
    storage: ref.watch(supabaseStorageServiceProvider),
    getFirebaseUid: () => ref.read(firebaseUidProvider),
  );
});

// ─── État ──────────────────────────────────────────────
@immutable
class DriverKycState {
  const DriverKycState({
    this.documents = const [],
    this.uploadingProgress = const {},
    this.status = DriverKycStatus.notStarted,
    this.isSubmitting = false,
    this.error,
    this.submittedAt,
  });

  final List<DriverDocument> documents;
  final Map<String, double> uploadingProgress;
  final DriverKycStatus status;
  final bool isSubmitting;
  final String? error;
  final DateTime? submittedAt;

  DriverKycState copyWith({
    List<DriverDocument>? documents,
    Map<String, double>? uploadingProgress,
    DriverKycStatus? status,
    bool? isSubmitting,
    String? error,
    DateTime? submittedAt,
    bool clearError = false,
  }) {
    return DriverKycState(
      documents: documents ?? this.documents,
      uploadingProgress: uploadingProgress ?? this.uploadingProgress,
      status: status ?? this.status,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      error: clearError ? null : (error ?? this.error),
      submittedAt: submittedAt ?? this.submittedAt,
    );
  }

  bool hasDocument(DriverDocumentType type) =>
      documents.any((d) => d.type == type);

  double? progressFor(DriverDocumentType type) =>
      uploadingProgress[type.name];

  bool get isUploading => uploadingProgress.isNotEmpty;

  bool get isComplete {
    final required = DriverDocumentType.values.where((t) => t.isRequired);
    return required.every(hasDocument);
  }

  double get progress {
    final required =
        DriverDocumentType.values.where((t) => t.isRequired).toList();
    final done = required.where(hasDocument).length;
    return required.isEmpty ? 0 : done / required.length;
  }
}

// ─── Notifier ──────────────────────────────────────────
class DriverKycNotifier extends StateNotifier<DriverKycState> {
  DriverKycNotifier(this._repo, this._picker) : super(const DriverKycState());

  final DriverKycRepository _repo;
  final ImagePicker _picker;

  /// Recharge les documents déjà téléversés (réouverture de l'app).
  Future<void> load() async {
    try {
      final docs = await _repo.fetch();
      if (!mounted) return;
      state = state.copyWith(documents: docs);
    } catch (_) {}
  }

  Future<void> pickAndUpload(DriverDocumentType type) async {
    try {
      final source = (type == DriverDocumentType.profilePhoto ||
              type == DriverDocumentType.vehiclePhoto)
          ? ImageSource.camera
          : ImageSource.gallery;

      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1920,
      );
      if (picked == null) return;

      state = state.copyWith(
        uploadingProgress: {
          ...state.uploadingProgress,
          type.name: 0.0,
        },
        clearError: true,
      );

      final doc = await _repo.upload(
        type: type,
        file: File(picked.path),
        onProgress: (p) {
          state = state.copyWith(
            uploadingProgress: {
              ...state.uploadingProgress,
              type.name: p,
            },
          );
        },
      );

      final docs =
          state.documents.where((d) => d.type != type).toList()..add(doc);
      final progress =
          Map<String, double>.from(state.uploadingProgress)..remove(type.name);

      state = state.copyWith(
        documents: docs,
        uploadingProgress: progress,
        status: DriverKycStatus.inProgress,
      );
    } catch (e) {
      final progress =
          Map<String, double>.from(state.uploadingProgress)..remove(type.name);
      state = state.copyWith(
        uploadingProgress: progress,
        error: 'Upload échoué : $e',
      );
    }
  }

  Future<void> removeDocument(DriverDocumentType type) async {
    try {
      await _repo.delete(type);
      state = state.copyWith(
        documents: state.documents.where((d) => d.type != type).toList(),
        status: DriverKycStatus.inProgress,
      );
    } catch (e) {
      state = state.copyWith(error: 'Suppression échouée : $e');
    }
  }

  Future<bool> submit() async {
    if (!state.isComplete) {
      state = state.copyWith(
        error: 'Veuillez fournir tous les documents requis.',
      );
      return false;
    }
    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      await _repo.submit();
      state = state.copyWith(
        isSubmitting: false,
        status: DriverKycStatus.pendingReview,
        submittedAt: DateTime.now(),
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

  void reset() => state = const DriverKycState();
}

final imagePickerDriverProvider = Provider<ImagePicker>((ref) {
  return ImagePicker();
});

final driverKycProvider = StateNotifierProvider.autoDispose<
    DriverKycNotifier, DriverKycState>((ref) {
  final n = DriverKycNotifier(
    ref.watch(driverKycRepositoryProvider),
    ref.watch(imagePickerDriverProvider),
  );
  n.load();
  return n;
});
