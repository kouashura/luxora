import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/providers/observability_providers.dart';

import '../../data/datasources/mock_payment_datasource.dart';
import '../../data/repositories/payment_repository_impl.dart';
import '../../domain/entities/invoice.dart';
import '../../domain/entities/payment_method.dart';
import '../../domain/repositories/payment_repository.dart';

// ─── Flag : mock ou Stripe ─────────────────────────────
const bool useMockPayment = true;

// ─── Datasource ────────────────────────────────────────
final mockPaymentDataSourceProvider = Provider<MockPaymentDataSource>((ref) {
  final ds = MockPaymentDataSource();
  ds.initialize();
  ref.onDispose(ds.dispose);
  return ds;
});

// ─── Repository ────────────────────────────────────────
final paymentRepositoryProvider = Provider<PaymentRepository>((ref) {
  if (useMockPayment) {
    return PaymentRepositoryImpl(ref.watch(mockPaymentDataSourceProvider));
  }
  throw UnimplementedError(
    'Stripe non configuré. Passe useMockPayment à true.',
  );
});

// ─── Streams ───────────────────────────────────────────
final paymentMethodsProvider =
    StreamProvider.autoDispose<List<PaymentMethod>>((ref) {
  return ref.watch(paymentRepositoryProvider).watchPaymentMethods();
});

final invoicesProvider = StreamProvider.autoDispose<List<Invoice>>((ref) {
  return ref.watch(paymentRepositoryProvider).watchInvoices();
});

// ─── Notifier ajout carte ──────────────────────────────
@immutable
class AddCardState {
  const AddCardState({this.isLoading = false, this.error});

  final bool isLoading;
  final String? error;
}

class AddCardNotifier extends StateNotifier<AddCardState> {
  AddCardNotifier(this._repo) : super(const AddCardState());

  final PaymentRepository _repo;

  Future<bool> add({
    required String number,
    required int expiryMonth,
    required int expiryYear,
    required String cvc,
    required String holderName,
  }) async {
    state = const AddCardState(isLoading: true);
    try {
      await _repo.addPaymentMethod(
        number: number,
        expiryMonth: expiryMonth,
        expiryYear: expiryYear,
        cvc: cvc,
        holderName: holderName,
      );
      state = const AddCardState();
      return true;
    } catch (e) {
      state = AddCardState(error: e.toString());
      return false;
    }
  }

  void reset() => state = const AddCardState();
}

final addCardProvider =
    StateNotifierProvider<AddCardNotifier, AddCardState>((ref) {
  return AddCardNotifier(ref.watch(paymentRepositoryProvider));
});

// ─── Notifier paiement ─────────────────────────────────
@immutable
class PaymentFlowState {
  const PaymentFlowState({this.isProcessing = false, this.error});

  final bool isProcessing;
  final String? error;
}

class PaymentFlowNotifier extends StateNotifier<PaymentFlowState> {
  PaymentFlowNotifier(this._ref, this._repo) : super(const PaymentFlowState());

  final Ref _ref;
  final PaymentRepository _repo;

  Future<PaymentIntentResult?> pay({
    required double amount,
    required String currency,
    required String paymentMethodId,
    String? rideId,
  }) async {
    state = const PaymentFlowState(isProcessing: true);
    final result = await _repo.createPaymentIntent(
      amount: amount,
      currency: currency,
      paymentMethodId: paymentMethodId,
      rideId: rideId,
    );
    final analytics = _ref.read(analyticsServiceProvider);
    if (result.succeeded) {
      await analytics.logPaymentCompleted(
        amount: amount,
        currency: currency,
      );
    } else {
      await analytics.logPaymentFailed(
        amount: amount,
        currency: currency,
        reason: result.errorMessage ?? 'unknown',
      );
    }
    state = PaymentFlowState(
      isProcessing: false,
      error: result.succeeded ? null : result.errorMessage,
    );
    return result;
  }

  void reset() => state = const PaymentFlowState();
}

final paymentFlowProvider =
    StateNotifierProvider<PaymentFlowNotifier, PaymentFlowState>((ref) {
  return PaymentFlowNotifier(ref, ref.watch(paymentRepositoryProvider));
});
