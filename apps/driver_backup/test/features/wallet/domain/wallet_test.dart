import 'package:flutter_test/flutter_test.dart';
import 'package:luxora_driver/features_driver/wallet/domain/entities/wallet.dart';

void main() {
  group('Wallet', () {
    test('isLow retourne true si balance < minBalance', () {
      const wallet = Wallet(
        balance: 500,
        minBalance: 1000,
        totalEarnings: 0,
        totalCommission: 0,
        totalRecharges: 0,
      );
      expect(wallet.isLow, isTrue);
      expect(wallet.canGoOnline, isFalse);
    });

    test('isLow retourne false si balance >= minBalance', () {
      const wallet = Wallet(
        balance: 1500,
        minBalance: 1000,
        totalEarnings: 0,
        totalCommission: 0,
        totalRecharges: 0,
      );
      expect(wallet.isLow, isFalse);
      expect(wallet.canGoOnline, isTrue);
    });

    test('progressToMin retourne 1.0 si balance >= minBalance', () {
      const wallet = Wallet(
        balance: 2000,
        minBalance: 1000,
        totalEarnings: 0,
        totalCommission: 0,
        totalRecharges: 0,
      );
      expect(wallet.progressToMin, 1.0);
    });

    test('progressToMin calcule correctement', () {
      const wallet = Wallet(
        balance: 500,
        minBalance: 1000,
        totalEarnings: 0,
        totalCommission: 0,
        totalRecharges: 0,
      );
      expect(wallet.progressToMin, 0.5);
    });
  });

  group('WalletTransaction', () {
    test('isCredit true pour type credit', () {
      final tx = WalletTransaction(
        id: 'tx1',
        type: WalletTxType.credit,
        amount: 1000,
        source: WalletTxSource.orangeMoney,
        description: 'Recharge',
        balanceAfter: 1000,
        createdAt: DateTime.now(),
      );
      expect(tx.isCredit, isTrue);
    });

    test('isCredit false pour type debit', () {
      final tx = WalletTransaction(
        id: 'tx2',
        type: WalletTxType.debit,
        amount: 200,
        source: WalletTxSource.commission,
        description: 'Commission',
        balanceAfter: 800,
        createdAt: DateTime.now(),
      );
      expect(tx.isCredit, isFalse);
    });
  });
}
