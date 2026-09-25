import 'package:flutter_test/flutter_test.dart';
import 'package:luxora/features/payment/data/datasources/mock_payment_datasource.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('MockPaymentDataSource', () {
    test('watchMethods démarre vide', () async {
      final ds = MockPaymentDataSource();
      await ds.initialize();
      final methods = await ds.watchMethods().first;
      expect(methods, isEmpty);
      await ds.dispose();
    });

    test('addMethod ajoute une carte Visa', () async {
      final ds = MockPaymentDataSource();
      await ds.initialize();
      final m = await ds.addMethod(
        number: '4242 4242 4242 4242',
        expiryMonth: 12,
        expiryYear: 2030,
        cvc: '123',
        holderName: 'Kouassi Shura',
      );
      expect(m.last4, '4242');
      expect(m.brand.name, 'visa');
      expect(m.isDefault, isTrue);
      await ds.dispose();
    });

    test('addMethod refuse un numéro trop court', () async {
      final ds = MockPaymentDataSource();
      await ds.initialize();
      expect(
        () => ds.addMethod(
          number: '1234',
          expiryMonth: 12,
          expiryYear: 2030,
          cvc: '123',
          holderName: 'X',
        ),
        throwsA(isA<Exception>()),
      );
      await ds.dispose();
    });

    test('createIntent réussit pour une carte normale', () async {
      final ds = MockPaymentDataSource();
      await ds.initialize();
      final m = await ds.addMethod(
        number: '4242 4242 4242 4242',
        expiryMonth: 12,
        expiryYear: 2030,
        cvc: '123',
        holderName: 'K',
      );
      final invoice = await ds.createIntent(
        amount: 5000,
        currency: 'XOF',
        paymentMethodId: m.id,
      );
      expect(invoice.status, 'paid');
      await ds.dispose();
    });

    test('createIntent échoue pour une carte finissant par 0000',
        () async {
      final ds = MockPaymentDataSource();
      await ds.initialize();
      final m = await ds.addMethod(
        number: '4242 4242 4242 0000',
        expiryMonth: 12,
        expiryYear: 2030,
        cvc: '123',
        holderName: 'K',
      );
      final invoice = await ds.createIntent(
        amount: 5000,
        currency: 'XOF',
        paymentMethodId: m.id,
      );
      expect(invoice.status, 'failed');
      await ds.dispose();
    });

    test('removeMethod supprime la carte', () async {
      final ds = MockPaymentDataSource();
      await ds.initialize();
      final m = await ds.addMethod(
        number: '4242 4242 4242 4242',
        expiryMonth: 12,
        expiryYear: 2030,
        cvc: '123',
        holderName: 'K',
      );
      await ds.removeMethod(m.id);
      final methods = await ds.watchMethods().first;
      expect(methods, isEmpty);
      await ds.dispose();
    });
  });
}
