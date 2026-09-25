import 'package:luxora_driver/features_driver/wallet/domain/entities/wallet.dart';

/// Données de test réutilisables.
abstract final class TestData {
  static const wallet = Wallet(
    balance: 1500,
    minBalance: 1000,
    totalEarnings: 5000,
    totalCommission: 1000,
    totalRecharges: 2000,
  );

  static const walletLow = Wallet(
    balance: 500,
    minBalance: 1000,
    totalEarnings: 0,
    totalCommission: 0,
    totalRecharges: 0,
  );

  static WalletTransaction creditTx({double amount = 1000}) =>
      WalletTransaction(
        id: 'tx_credit',
        type: WalletTxType.credit,
        amount: amount,
        source: WalletTxSource.orangeMoney,
        description: 'Recharge test',
        balanceAfter: amount,
        createdAt: DateTime(2026, 9, 24),
      );

  static WalletTransaction debitTx({double amount = 200}) =>
      WalletTransaction(
        id: 'tx_debit',
        type: WalletTxType.debit,
        amount: amount,
        source: WalletTxSource.commission,
        description: 'Commission test',
        balanceAfter: 800,
        createdAt: DateTime(2026, 9, 24),
      );
}
