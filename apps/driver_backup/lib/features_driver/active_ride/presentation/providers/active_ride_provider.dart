import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/services/providers/driver_location_providers.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';
import '../../data/repositories/active_ride_repository.dart';
import '../../domain/entities/active_ride.dart';

// ─── Repository ────────────────────────────────────────
final activeRideRepositoryProvider =
    Provider<ActiveRideRepository>((ref) {
  return ActiveRideRepository(
    ref.watch(firebaseFirestoreDriverProvider),
    ref.watch(walletRepositoryProvider),
  );
});

// ─── Stream de la course active ────────────────────────
final activeRideProvider =
    StreamProvider.autoDispose<ActiveRide?>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();

  final stream =
      ref.watch(activeRideRepositoryProvider).watchActiveRide(uid);

  // Auto-démarrage du tracking GPS quand une course active est détectée
  stream.listen((ride) {
    final locationService = ref.read(driverLocationServiceProvider);
    if (ride != null) {
      locationService.updateBookingId(ride.bookingId);
    } else {
      locationService.updateBookingId(null);
    }
  });

  return stream;
});

// ─── Actions ───────────────────────────────────────────
@immutable
class RideFlowState {
  const RideFlowState({this.isLoading = false, this.error});

  final bool isLoading;
  final String? error;
}

class RideFlowNotifier extends StateNotifier<RideFlowState> {
  RideFlowNotifier(this._ref, this._repo) : super(const RideFlowState());

  final Ref _ref;
  final ActiveRideRepository _repo;

  Future<bool> updateStatus({
    required String bookingId,
    required ActiveRideStatus status,
  }) async {
    state = const RideFlowState(isLoading: true);
    try {
      await _repo.updateStatus(bookingId: bookingId, status: status);

      // Synchronise le bookingId dans le service de tracking GPS
      final locationService = _ref.read(driverLocationServiceProvider);
      locationService.updateBookingId(bookingId);

      state = const RideFlowState();
      return true;
    } catch (e) {
      state = RideFlowState(error: e.toString());
      return false;
    }
  }

  Future<bool> completeRide(String bookingId) async {
    state = const RideFlowState(isLoading: true);
    try {
      await _repo.completeRide(bookingId);

      // Arrête le tracking GPS course
      _ref.read(driverLocationServiceProvider).updateBookingId(null);

      state = const RideFlowState();
      return true;
    } catch (e) {
      state = RideFlowState(error: e.toString());
      return false;
    }
  }
}

final rideFlowProvider =
    StateNotifierProvider<RideFlowNotifier, RideFlowState>((ref) {
  return RideFlowNotifier(ref, ref.watch(activeRideRepositoryProvider));
});
