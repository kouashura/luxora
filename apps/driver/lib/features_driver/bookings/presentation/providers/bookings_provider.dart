import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/services/providers/driver_location_providers.dart';
import '../../data/repositories/bookings_repository.dart';
import '../../domain/entities/booking_detail.dart';
import '../../domain/entities/driver_booking.dart';

// ─── Repository ────────────────────────────────────────
final bookingsRepositoryProvider = Provider<BookingsRepository>((ref) {
  return BookingsRepository(ref.watch(firebaseFirestoreDriverProvider));
});

// ─── Filtre actif ──────────────────────────────────────
final bookingsFilterProvider =
    StateProvider<BookingsPeriod>((ref) => BookingsPeriod.all);

// ─── Stream des bookings ───────────────────────────────
final bookingsProvider =
    StreamProvider.autoDispose<List<DriverBooking>>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  final period = ref.watch(bookingsFilterProvider);
  return ref
      .watch(bookingsRepositoryProvider)
      .watchBookings(driverId: uid, period: period);
});

// ─── Stats agrégées ────────────────────────────────────
@immutable
class BookingsStats {
  const BookingsStats({
    this.count = 0,
    this.totalNet = 0,
    this.totalKm = 0,
    this.totalMin = 0,
  });

  final int count;
  final double totalNet;
  final double totalKm;
  final int totalMin;
}

final bookingsStatsProvider =
    Provider.autoDispose<BookingsStats>((ref) {
  final async = ref.watch(bookingsProvider);
  return async.maybeWhen(
    data: (list) {
      double net = 0;
      double km = 0;
      int min = 0;
      for (final b in list) {
        net += b.netAmount;
        km += b.distanceKm ?? 0;
        min += b.durationMin ?? 0;
      }
      return BookingsStats(
        count: list.length,
        totalNet: net,
        totalKm: km,
        totalMin: min,
      );
    },
    orElse: () => const BookingsStats(),
  );
});


// ─── Détail d'une course ────────────────────────────────
final bookingDetailProvider = FutureProvider.autoDispose
    .family<BookingDetail?, String>((ref, bookingId) {
  return ref
      .watch(bookingsRepositoryProvider)
      .getBookingDetail(bookingId);
});

// ─── Actions ────────────────────────────────────────────
@immutable
class BookingActionState {
  const BookingActionState({this.isLoading = false, this.error});

  final bool isLoading;
  final String? error;
}

class BookingActionNotifier extends StateNotifier<BookingActionState> {
  BookingActionNotifier(this._repo) : super(const BookingActionState());

  final BookingsRepository _repo;

  Future<bool> rateClient({
    required String bookingId,
    required double rating,
    String? comment,
  }) async {
    state = const BookingActionState(isLoading: true);
    try {
      await _repo.rateClient(
        bookingId: bookingId,
        rating: rating,
        comment: comment,
      );
      state = const BookingActionState();
      return true;
    } catch (e) {
      state = BookingActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> reportIncident({
    required String bookingId,
    required String reason,
    String? details,
  }) async {
    state = const BookingActionState(isLoading: true);
    try {
      await _repo.reportIncident(
        bookingId: bookingId,
        reason: reason,
        details: details,
      );
      state = const BookingActionState();
      return true;
    } catch (e) {
      state = BookingActionState(error: e.toString());
      return false;
    }
  }
}

final bookingActionProvider =
    StateNotifierProvider<BookingActionNotifier, BookingActionState>((ref) {
  return BookingActionNotifier(ref.watch(bookingsRepositoryProvider));
});
