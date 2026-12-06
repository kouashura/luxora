import 'package:flutter_test/flutter_test.dart';
import 'package:luxora_driver/features_driver/stats/domain/entities/driver_stats.dart';

void main() {
  group('DriverStats', () {
    test('netEarnings = totalEarnings - totalCommission', () {
      const stats = DriverStats(
        totalEarnings: 10000,
        totalCommission: 2000,
      );
      expect(stats.netEarnings, 8000);
    });

    test('valeurs par défaut sont 0', () {
      const stats = DriverStats();
      expect(stats.totalTrips, 0);
      expect(stats.totalEarnings, 0);
      expect(stats.rating, 5.0);
    });
  });

  group('DailyStat', () {
    test('création correcte', () {
      final stat = DailyStat(
        date: DateTime(2026, 9, 24),
        trips: 5,
        earnings: 4000,
      );
      expect(stat.trips, 5);
      expect(stat.earnings, 4000);
    });
  });

  group('TopClient', () {
    test('création correcte', () {
      const client = TopClient(
        name: 'Kouassi',
        trips: 10,
        totalSpent: 15000,
      );
      expect(client.name, 'Kouassi');
      expect(client.trips, 10);
    });
  });
}
