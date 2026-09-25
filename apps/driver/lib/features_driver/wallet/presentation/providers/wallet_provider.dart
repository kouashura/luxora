import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/services/providers/driver_location_providers.dart';
import '../../data/repositories/wallet_repository.dart';
import '../../domain/entities/wallet.dart';

// ─── Repository ────────────────────────────────────────
final walletRepositoryProvider = Provider<WalletRepository>((ref) {
  return WalletRepository(ref.watch(firebaseFirestoreDriverProvider));
});

// ─── Streams ───────────────────────────────────────────
final walletProvider = StreamProvider.autoDispose<Wallet?>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(walletRepositoryProvider).watchWallet(uid);
});

final walletTransactionsProvider =
    StreamProvider.autoDispose<List<WalletTransaction>>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(walletRepositoryProvider).watchTransactions(uid);
});

// ─── Actions ───────────────────────────────────────────
@immutable
class WalletActionState {
  const WalletActionState({this.isLoading = false, this.error});

  final bool isLoading;
  final String? error;
}

class WalletActionNotifier extends StateNotifier<WalletActionState> {
  WalletActionNotifier(this._ref) : super(const WalletActionState());

  final Ref _ref;

  Future<bool> recharge({
    required double amount,
    required WalletTxSource source,
    required String description,
  }) async {
    final uid = _ref.read(firebaseUidProvider);
    if (uid == null) {
      state = const WalletActionState(error: 'Non connecté.');
      return false;
    }

    state = const WalletActionState(isLoading: true);

    try {
      await _ref.read(walletRepositoryProvider).credit(
            driverId: uid,
            amount: amount,
            source: source,
            description: description,
          );
      state = const WalletActionState();
      return true;
    } catch (e) {
      state = WalletActionState(error: e.toString());
      return false;
    }
  }
}

final walletActionProvider =
    StateNotifierProvider<WalletActionNotifier, WalletActionState>((ref) {
  return WalletActionNotifier(ref);
});
