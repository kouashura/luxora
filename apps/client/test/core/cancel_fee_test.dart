import 'package:flutter_test/flutter_test.dart';
import 'package:luxora/core/services/pricing_service.dart';

void main() {
  const s = PricingService();
  final t = DateTime(2026, 12, 6, 12);

  test('frais d\'annulation selon le moment', () {
    expect(s.cancellationFee(status: 'pending'), 0);
    expect(
      s.cancellationFee(
          status: 'accepted',
          acceptedAt: t.subtract(const Duration(seconds: 60)),
          now: t),
      0,
    );
    expect(
      s.cancellationFee(
          status: 'driver_arriving',
          acceptedAt: t.subtract(const Duration(seconds: 300)),
          now: t),
      500,
    );
    expect(s.cancellationFee(status: 'arrived'), 1000);
  });
}
