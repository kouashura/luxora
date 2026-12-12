import 'package:cloud_firestore/cloud_firestore.dart';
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
      // Recharge directe désactivée : seul le serveur crédite le solde.
      state = const WalletActionState(
        error: "Rechargez auprès d'un agent LUXORA.",
      );
      return false;
    } catch (e) {
      state = WalletActionState(error: e.toString());
      return false;
    }
  }

  /// Demande de recharge à un agent LUXORA (l'agent crédite à distance).
  Future<bool> requestAgentRecharge({required double amount}) async {
    final uid = _ref.read(firebaseUidProvider);
    if (uid == null) {
      state = const WalletActionState(error: 'Non connecté.');
      return false;
    }
    state = const WalletActionState(isLoading: true);
    try {
      final db = _ref.read(firebaseFirestoreDriverProvider);
      final snap = await db.collection('drivers').doc(uid).get();
      final m = snap.data() ?? {};
      final phone = (m['phoneNumber'] ?? '').toString().trim();
      final plate = (m['vehiclePlate'] ?? '').toString().trim();
      if (phone.isEmpty || plate.isEmpty) {
        state = const WalletActionState(
          error: 'Renseignez votre téléphone et votre immatriculation '
              'dans « Mon véhicule » avant de demander une recharge.',
        );
        return false;
      }
      final pending = await db
          .collection('agentRequests')
          .where('driverId', isEqualTo: uid)
          .where('status', isEqualTo: 'pending')
          .limit(1)
          .get();
      if (pending.docs.isNotEmpty) {
        state = const WalletActionState(
          error: 'Une demande est déjà en attente. Contactez un agent LUXORA.',
        );
        return false;
      }
      var name = '${m['firstName'] ?? ''} ${m['lastName'] ?? ''}'.trim();
      if (name.isEmpty) name = 'Chauffeur';
      await db.collection('agentRequests').add({
        'driverId': uid,
        'driverName': name,
        'driverPhone': phone,
        'amount': amount.round(),
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
      state = const WalletActionState();
      return true;
    } catch (e) {
      state = WalletActionState(error: 'Demande impossible : $e');
      return false;
    }
  }
}

final walletActionProvider =
    StateNotifierProvider<WalletActionNotifier, WalletActionState>((ref) {
  return WalletActionNotifier(ref);
});
