import '../entities/invoice.dart';
import '../entities/payment_method.dart';

/// Résultat d'une intention de paiement.
class PaymentIntentResult {
  const PaymentIntentResult({
    required this.intentId,
    required this.invoiceId,
    required this.succeeded,
    this.errorMessage,
  });

  final String intentId;
  final String invoiceId;
  final bool succeeded;
  final String? errorMessage;
}

/// Contrat du repository paiement.
abstract class PaymentRepository {
  // ─── Cartes ────────────────────────────────────────
  Stream<List<PaymentMethod>> watchPaymentMethods();
  Future<PaymentMethod> addPaymentMethod({
    required String number,
    required int expiryMonth,
    required int expiryYear,
    required String cvc,
    required String holderName,
  });
  Future<void> removePaymentMethod(String id);
  Future<void> setDefaultPaymentMethod(String id);

  // ─── Paiements ─────────────────────────────────────
  Future<PaymentIntentResult> createPaymentIntent({
    required double amount,
    required String currency,
    required String paymentMethodId,
    String? rideId,
  });

  // ─── Factures ──────────────────────────────────────
  Stream<List<Invoice>> watchInvoices();
  Future<Invoice?> getInvoice(String id);
}
