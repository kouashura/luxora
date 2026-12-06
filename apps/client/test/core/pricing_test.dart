import 'package:flutter_test/flutter_test.dart';
import 'package:luxora/core/services/pricing_service.dart';

void main() {
  const s = PricingService();
  final calm = DateTime(2026, 12, 6, 11, 0); // dimanche, hors pointe

  test('course courte, gamme standard 1.0 (comparaison Yango)', () {
    final q = s.quote(distanceKm: 5, durationMin: 12, vehicleId: 'x', now: calm);
    expect(q.classMultiplier, 1.8);
    expect(q.total % 100, 0);
  });

  test('pointe majore', () {
    final peak = DateTime(2026, 12, 7, 8, 0); // lundi 8h
    final a = s.quote(distanceKm: 8, durationMin: 20, now: calm);
    final b = s.quote(distanceKm: 8, durationMin: 20, now: peak);
    expect(b.total > a.total, true);
  });

  test('surge plafonne et minimum applique', () {
    expect(s.demandSurge(50, 1), 1.5);
    final q = s.quote(distanceKm: 0.2, durationMin: 1, now: calm);
    expect(q.minimumApplied, true);
  });

  test('negociation bornee et attente', () {
    expect(s.clampOffer(1, 3000), 2700);
    expect(s.clampOffer(99999, 3000), 3900);
    expect(s.waitingCost(2), 0);
    expect(s.waitingCost(5), 1000);
  });
}
