import 'package:equatable/equatable.dart';

/// Type de transaction wallet.
enum WalletTxType {
  credit('Crédit'),
  debit('Débit');

  const WalletTxType(this.label);
  final String label;
}

/// Source d'une transaction.
enum WalletTxSource {
  orangeMoney('Orange Money'),
  mtnMoney('MTN Money'),
  moovMoney('Moov Money'),
  wave('Wave'),
  agent('Agent LUXORA'),
  commission('Commission LUXORA'),
  adjustment('Ajustement');

  const WalletTxSource(this.label);
  final String label;
}

/// Une transaction du portefeuille.
class WalletTransaction extends Equatable {
  const WalletTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.source,
    required this.description,
    required this.balanceAfter,
    required this.createdAt,
    this.bookingId,
  });

  final String id;
  final WalletTxType type;
  final double amount;
  final WalletTxSource source;
  final String description;
  final double balanceAfter;
  final DateTime createdAt;
  final String? bookingId;

  bool get isCredit => type == WalletTxType.credit;

  @override
  List<Object?> get props => [id, type, amount, createdAt];
}

/// État du portefeuille.
class Wallet extends Equatable {
  const Wallet({
    required this.balance,
    required this.minBalance,
    required this.totalEarnings,
    required this.totalCommission,
    required this.totalRecharges,
    this.currency = 'XOF',
    this.lastUpdate,
  });

  final double balance;
  final double minBalance;
  final double totalEarnings;
  final double totalCommission;
  final double totalRecharges;
  final String currency;
  final DateTime? lastUpdate;

  bool get isLow => balance < minBalance;

  bool get canGoOnline => !isLow;

  double get progressToMin =>
      minBalance == 0 ? 1.0 : (balance / minBalance).clamp(0.0, 1.0);

  @override
  List<Object?> get props => [balance, minBalance];
}
