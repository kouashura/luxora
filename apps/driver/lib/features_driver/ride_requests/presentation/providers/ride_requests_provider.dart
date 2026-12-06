import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/services/providers/driver_location_providers.dart';
import '../../data/repositories/ride_requests_repository.dart';
import '../../domain/entities/ride_request.dart';

final rideRequestsRepositoryProvider =
    Provider<RideRequestsRepository>((ref) {
  return RideRequestsRepository(
    ref.watch(firebaseFirestoreDriverProvider),
  );
});

final pendingRideRequestsProvider =
    StreamProvider.autoDispose<List<RideRequest>>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  return ref
      .watch(rideRequestsRepositoryProvider)
      .watchPendingRequests()
      .map((list) => uid == null
          ? list
          : list.where((r) => !r.declinedBy.contains(uid)).toList());
});

@immutable
class RideActionState {
  const RideActionState({this.processingIds = const {}, this.error});

  final Set<String> processingIds;
  final String? error;

  RideActionState copyWith({
    Set<String>? processingIds,
    String? error,
    bool clearError = false,
  }) {
    return RideActionState(
      processingIds: processingIds ?? this.processingIds,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class RideActionNotifier extends StateNotifier<RideActionState> {
  RideActionNotifier(this._ref) : super(const RideActionState());

  final Ref _ref;

  Future<bool> accept(RideRequest request) async {
    final uid = _ref.read(firebaseUidProvider);
    if (uid == null) return false;

    state = state.copyWith(
      processingIds: {...state.processingIds, request.bookingId},
      clearError: true,
    );

    try {
      // Récupère la position actuelle du chauffeur
      final locationService = _ref.read(driverLocationServiceProvider);
      final position = await locationService.getCurrentPosition();

      await _ref.read(rideRequestsRepositoryProvider).acceptRide(
            bookingId: request.bookingId,
            driverId: uid,
            latitude: position?.latitude,
            longitude: position?.longitude,
          );

      // Démarre le tracking GPS pour cette course
      locationService.startTracking(uid, bookingId: request.bookingId);
      state = state.copyWith(
        processingIds:
            state.processingIds.difference({request.bookingId}),
      );
      return true;
    } catch (e) {
      state = RideActionState(
        processingIds:
            state.processingIds.difference({request.bookingId}),
        error: e.toString(),
      );
      return false;
    }
  }

  Future<bool> decline(RideRequest request) async {
    final uid = _ref.read(firebaseUidProvider);
    if (uid == null) return false;

    state = state.copyWith(
      processingIds: {...state.processingIds, request.bookingId},
      clearError: true,
    );

    try {
      await _ref.read(rideRequestsRepositoryProvider).declineRide(
            bookingId: request.bookingId,
            driverId: uid,
          );
      state = state.copyWith(
        processingIds:
            state.processingIds.difference({request.bookingId}),
      );
      return true;
    } catch (e) {
      state = RideActionState(
        processingIds:
            state.processingIds.difference({request.bookingId}),
        error: e.toString(),
      );
      return false;
    }
  }
}

final rideActionProvider =
    StateNotifierProvider<RideActionNotifier, RideActionState>((ref) {
  return RideActionNotifier(ref);
});
