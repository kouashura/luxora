import 'package:flutter_test/flutter_test.dart';
import 'package:luxora_driver/features_driver/earnings/domain/entities/earning.dart';

void main() {
  group('Earning', () {
    test('commission calcule correctement', () {
      final earning = Earning(
        id: 'e1',
        bookingId: 'b1',
        grossAmount: 1000,
        commissionRate: 0.2,
        netAmount: 800,
        status: EarningStatus.available,
        completedAt: DateTime.now(),
      );
      expect(earning.commission, 200);
    });
  });

  group('EarningsSummary', () {
    test('balance = totalEarnings - totalPayouts', () {
      const summary = EarningsSummary(
        totalEarnings: 5000,
        totalPayouts: 2000,
      );
      expect(summary.balance, 3000);
    });

    test('balance = 0 par défaut', () {
      const summary = EarningsSummary();
      expect(summary.balance, 0);
    });
  });

  group('PayoutStatus', () {
    test('labels sont corrects', () {
      expect(PayoutStatus.pending.label, 'En cours');
      expect(PayoutStatus.completed.label, 'Complété');
      expect(PayoutStatus.failed.label, 'Échoué');
    });
  });
}
