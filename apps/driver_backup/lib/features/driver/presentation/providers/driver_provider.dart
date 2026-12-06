import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/firebase/providers/firestore_providers.dart';
import '../../data/repositories/driver_repository.dart';
import '../../data/repositories/favorite_drivers_repository_firestore.dart';
import '../../data/repositories/favorite_drivers_repository_mock.dart';
import '../../domain/entities/driver.dart';
import '../../domain/repositories/favorite_drivers_repository.dart';

// ─── Flag : mock ou Firestore ──────────────────────────
const bool useMockFavorites = false;

// ─── Repository favoris ────────────────────────────────
final favoriteDriversRepositoryProvider =
    Provider<FavoriteDriversRepository>((ref) {
  if (useMockFavorites) {
    final mock = FavoriteDriversRepositoryMock(
      initialFavoriteIds: const ['alexandre', 'marie', 'thomas'],
    );
    ref.onDispose(mock.dispose);
    return mock;
  }

  return FavoriteDriversRepositoryFirestore(
    firestore: ref.watch(firestoreServiceProvider),
    getUid: () => ref.read(firebaseUidProvider),
  );
});

// ─── Stream des favoris ────────────────────────────────
final favoriteDriversProvider =
    StreamProvider.autoDispose<List<Driver>>((ref) {
  return ref.watch(favoriteDriversRepositoryProvider).watchFavoriteDrivers();
});

// ─── Actions (add / remove) ────────────────────────────
@immutable
class FavoriteActionState {
  const FavoriteActionState({
    this.processingIds = const {},
    this.error,
  });

  final Set<String> processingIds;
  final String? error;

  FavoriteActionState copyWith({
    Set<String>? processingIds,
    String? error,
    bool clearError = false,
  }) {
    return FavoriteActionState(
      processingIds: processingIds ?? this.processingIds,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class FavoriteActionNotifier extends StateNotifier<FavoriteActionState> {
  FavoriteActionNotifier(this._repo) : super(const FavoriteActionState());

  final FavoriteDriversRepository _repo;

  Future<bool> toggle(String driverId, {required bool isFavorite}) async {
    state = state.copyWith(
      processingIds: {...state.processingIds, driverId},
      clearError: true,
    );

    try {
      if (isFavorite) {
        await _repo.addFavorite(driverId);
      } else {
        await _repo.removeFavorite(driverId);
      }
      state = state.copyWith(
        processingIds: state.processingIds.difference({driverId}),
      );
      return true;
    } catch (e) {
      state = FavoriteActionState(
        processingIds: state.processingIds.difference({driverId}),
        error: e.toString(),
      );
      return false;
    }
  }
}

final favoriteActionProvider = StateNotifierProvider<
    FavoriteActionNotifier, FavoriteActionState>((ref) {
  return FavoriteActionNotifier(
    ref.watch(favoriteDriversRepositoryProvider),
  );
});

// ─── Provider "isFavorite(driverId)" ───────────────────
final isFavoriteProvider =
    FutureProvider.autoDispose.family<bool, String>((ref, driverId) {
  return ref
      .watch(favoriteDriversRepositoryProvider)
      .isFavorite(driverId);
});

// ─── Repository mock legacy (utilisé ailleurs) ─────────
final driverRepositoryProvider = Provider<DriverRepository>((ref) {
  return MockDriverRepository();
});
