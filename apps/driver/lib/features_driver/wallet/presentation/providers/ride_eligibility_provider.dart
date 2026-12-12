import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/services/providers/driver_location_providers.dart';
import '../../domain/wallet_rules.dart';

class BalanceInfo extends Equatable {
  const BalanceInfo({required this.balance, required this.minBalance});

  final double balance;
  final double minBalance;

  bool get canReceive => balance >= minBalance;

  @override
  List<Object?> get props => [balance, minBalance];
}

/// Lecture légère : uniquement le solde, sans les requêtes de totaux.
final balanceInfoProvider = StreamProvider<BalanceInfo?>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return Stream.value(null);
  return ref
      .watch(firebaseFirestoreDriverProvider)
      .collection('drivers')
      .doc(uid)
      .snapshots()
      .map<BalanceInfo?>((snap) {
        final d = snap.data();
        if (d == null) return null;
        return BalanceInfo(
          balance: (d['walletBalance'] as num?)?.toDouble() ?? 0,
          minBalance: (d['walletMinBalance'] as num?)?.toDouble() ??
              kDefaultMinBalance,
        );
      })
      .distinct();
});

/// Faux tant que le solde n'est pas chargé ou si la lecture échoue.
final canReceiveRidesProvider = Provider<bool>((ref) {
  return ref.watch(balanceInfoProvider).valueOrNull?.canReceive ?? false;
});
