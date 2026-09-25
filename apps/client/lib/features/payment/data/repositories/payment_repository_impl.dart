import '../../domain/entities/invoice.dart';
import '../../domain/entities/payment_method.dart';
import '../../domain/repositories/payment_repository.dart';
import '../datasources/mock_payment_datasource.dart';

/// Implémentation du repository paiement basée sur le mock local.
class PaymentRepositoryImpl implements PaymentRepository {
  PaymentRepositoryImpl(this._mock);

  final MockPaymentDataSource _mock;

  @override
  Stream<List<PaymentMethod>> watchPaymentMethods() =>
      _mock.watchMethods();

  @override
  Future<PaymentMethod> addPaymentMethod({
    required String number,
    required int expiryMonth,
    required int expiryYear,
    required String cvc,
    required String holderName,
  }) {
    return _mock.addMethod(
      number: number,
      expiryMonth: expiryMonth,
      expiryYear: expiryYear,
      cvc: cvc,
      holderName: holderName,
    );
  }

  @override
  Future<void> removePaymentMethod(String id) => _mock.removeMethod(id);

  @override
  Future<void> setDefaultPaymentMethod(String id) => _mock.setDefault(id);

  @override
  Future<PaymentIntentResult> createPaymentIntent({
    required double amount,
    required String currency,
    required String paymentMethodId,
    String? rideId,
  }) async {
    try {
      final invoice = await _mock.createIntent(
        amount: amount,
        currency: currency,
        paymentMethodId: paymentMethodId,
        rideId: rideId,
      );
      return PaymentIntentResult(
        intentId: 'pi_${invoice.id}',
        invoiceId: invoice.id,
        succeeded: invoice.status == 'paid',
        errorMessage:
            invoice.status == 'paid' ? null : 'Paiement refusé.',
      );
    } catch (e) {
      return PaymentIntentResult(
        intentId: '',
        invoiceId: '',
        succeeded: false,
        errorMessage: e.toString(),
      );
    }
  }

  @override
  Stream<List<Invoice>> watchInvoices() {
    return _mock.watchInvoices().map(
          (list) => list.map((m) => m.toEntity()).toList(),
        );
  }

  @override
  Future<Invoice?> getInvoice(String id) async {
    final list = await _mock.watchInvoices().first;
    try {
      return list.firstWhere((m) => m.id == id).toEntity();
    } catch (_) {
      return null;
    }
  }
}
