import 'package:flutter_test/flutter_test.dart';
import 'package:luxora_driver/features_driver/bookings/domain/entities/driver_booking.dart';

void main() {
  group('DriverBooking', () {
    final booking = DriverBooking(
      id: 'b1',
      clientName: 'Kouassi',
      pickupAddress: 'Tour Eiffel',
      destinationAddress: 'Arc de Triomphe',
      grossAmount: 1000,
      netAmount: 800,
      commission: 200,
      status: BookingStatus.completed,
      completedAt: DateTime(2026, 9, 24),
    );

    test('isCompleted retourne true pour status completed', () {
      expect(booking.isCompleted, isTrue);
    });

    test('isCompleted retourne false pour autre status', () {
      final b2 = booking.copyWith(status: BookingStatus.cancelled);
      expect(b2.isCompleted, isFalse);
    });

    test('commission = 20% du grossAmount', () {
      expect(booking.commission, 200);
      expect(booking.netAmount, 800);
    });
  });

  group('BookingsPeriod', () {
    test('labels sont corrects', () {
      expect(BookingsPeriod.today.label, 'Aujourd\'hui');
      expect(BookingsPeriod.week.label, 'Cette semaine');
      expect(BookingsPeriod.month.label, 'Ce mois');
      expect(BookingsPeriod.all.label, 'Tout');
    });
  });
}
