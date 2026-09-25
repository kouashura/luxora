import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/services/providers/driver_location_providers.dart';
import '../../data/repositories/earnings_repository.dart';
import '../../data/repositories/payout_methods_repository.dart';
import '../../domain/entities/earning.dart';
import '../../domain/entities/payout_method.dart';

// ─── Repositories ──────────────────────────────────────
final earningsRepositoryProvider = Provider<EarningsRepository>((ref) {
  return EarningsRepository(ref.watch(firebaseFirestoreDriverProvider));
});

final payoutMethodsRepositoryProvider =
    Provider<PayoutMethodsRepository>((ref) {
  return PayoutMethodsRepository(ref.watch(firebaseFirestoreDriverProvider));
});

// ─── Streams ───────────────────────────────────────────
final earningsProvider =
    StreamProvider.autoDispose<List<Earning>>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(earningsRepositoryProvider).watchEarnings(uid);
});

final payoutsProvider =
    StreamProvider.autoDispose<List<PayoutRequest>>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(earningsRepositoryProvider).watchPayouts(uid);
});

final payoutMethodProvider =
    StreamProvider.autoDispose<PayoutMethod?>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(payoutMethodsRepositoryProvider).watchMethod(uid);
});

// ─── Résumé ────────────────────────────────────────────
final earningsSummaryProvider =
    Provider.autoDispose<EarningsSummary>((ref) {
  final earningsAsync = ref.watch(earningsProvider);
  final payoutsAsync = ref.watch(payoutsProvider);

  return earningsAsync.maybeWhen(
    data: (earnings) {
      final now = DateTime.now();
      final todayStart = DateTime(now.year, now.month, now.day);
      final weekStart = todayStart.subtract(Duration(days: now.weekday - 1));
      final monthStart = DateTime(now.year, now.month, 1);

      double today = 0;
      double week = 0;
      double month = 0;
      double total = 0;

      for (final e in earnings) {
        total += e.netAmount;
        if (e.completedAt.isAfter(todayStart)) today += e.netAmount;
        if (e.completedAt.isAfter(weekStart)) week += e.netAmount;
        if (e.completedAt.isAfter(monthStart)) month += e.netAmount;
      }

      final payoutsTotal = payoutsAsync.maybeWhen(
        data: (payouts) => payouts
            .where((p) => p.status == PayoutStatus.completed)
            .fold<double>(0, (sum, p) => sum + p.amount),
        orElse: () => 0.0,
      );

      final pendingPayout = payoutsAsync.maybeWhen(
        data: (payouts) => payouts
            .where((p) =>
                p.status == PayoutStatus.pending ||
                p.status == PayoutStatus.processing)
            .fold<double>(0, (sum, p) => sum + p.amount),
        orElse: () => 0.0,
      );

      return EarningsSummary(
        today: today,
        week: week,
        month: month,
        totalEarnings: total,
        totalPayouts: payoutsTotal,
        pendingPayout: pendingPayout,
      );
    },
    orElse: () => const EarningsSummary(),
  );
});

// ─── Actions ───────────────────────────────────────────
@immutable
class PayoutActionState {
  const PayoutActionState({this.isLoading = false, this.error});

  final bool isLoading;
  final String? error;
}

class PayoutActionNotifier extends StateNotifier<PayoutActionState> {
  PayoutActionNotifier(this._ref) : super(const PayoutActionState());

  final Ref _ref;

  Future<bool> request({
    required double amount,
    required String method,
  }) async {
    final uid = _ref.read(firebaseUidProvider);
    if (uid == null) {
      state = const PayoutActionState(error: 'Non connecté.');
      return false;
    }

    state = const PayoutActionState(isLoading: true);

    try {
      await _ref.read(earningsRepositoryProvider).requestPayout(
            driverId: uid,
            amount: amount,
            method: method,
          );
      state = const PayoutActionState();
      return true;
    } catch (e) {
      state = PayoutActionState(error: e.toString());
      return false;
    }
  }
}

final payoutActionProvider =
    StateNotifierProvider<PayoutActionNotifier, PayoutActionState>((ref) {
  return PayoutActionNotifier(ref);
});

@immutable
class PayoutMethodActionState {
  const PayoutMethodActionState({this.isLoading = false, this.error});

  final bool isLoading;
  final String? error;
}

class PayoutMethodActionNotifier
    extends StateNotifier<PayoutMethodActionState> {
  PayoutMethodActionNotifier(this._ref)
      : super(const PayoutMethodActionState());

  final Ref _ref;

  Future<bool> save(PayoutMethod method) async {
    final uid = _ref.read(firebaseUidProvider);
    if (uid == null) {
      state = const PayoutMethodActionState(error: 'Non connecté.');
      return false;
    }

    state = const PayoutMethodActionState(isLoading: true);

    try {
      await _ref
          .read(payoutMethodsRepositoryProvider)
          .saveMethod(driverId: uid, method: method);
      state = const PayoutMethodActionState();
      return true;
    } catch (e) {
      state = PayoutMethodActionState(error: e.toString());
      return false;
    }
  }
}

final payoutMethodActionProvider = StateNotifierProvider<
    PayoutMethodActionNotifier, PayoutMethodActionState>((ref) {
  return PayoutMethodActionNotifier(ref);
});
