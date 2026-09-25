import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/payment_method.dart';
import '../models/invoice_model.dart';
import '../models/payment_method_model.dart';

/// Datasource paiement 100 % local (SharedPreferences).
///
/// - Persiste les cartes et factures
/// - Simule une latence réseau (400-800 ms)
/// - Simule un refus si le numéro de carte finit par "0000"
class MockPaymentDataSource {
  MockPaymentDataSource();

  static const _kMethodsKey = 'mock_payment_methods';
  static const _kInvoicesKey = 'mock_payment_invoices';

  final _methodsController =
      StreamController<List<PaymentMethod>>.broadcast();
  final _invoicesController =
      StreamController<List<InvoiceModel>>.broadcast();

  List<PaymentMethodModel> _methods = [];
  List<InvoiceModel> _invoices = [];
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    final prefs = await SharedPreferences.getInstance();

    _methods = _decodeList<PaymentMethodModel>(
      prefs.getString(_kMethodsKey),
      PaymentMethodModel.fromJson,
    );
    _invoices = _decodeList<InvoiceModel>(
      prefs.getString(_kInvoicesKey),
      InvoiceModel.fromJson,
    );

    _initialized = true;
    _emitMethods();
    _emitInvoices();
  }

  // ─── Streams ───────────────────────────────────────
  Stream<List<PaymentMethod>> watchMethods() async* {
    await initialize();
    yield _methods.map((m) => m.toEntity()).toList();
    yield* _methodsController.stream;
  }

  Stream<List<InvoiceModel>> watchInvoices() async* {
    await initialize();
    yield List.unmodifiable(_invoices);
    yield* _invoicesController.stream;
  }

  // ─── Cartes ────────────────────────────────────────
  Future<PaymentMethod> addMethod({
    required String number,
    required int expiryMonth,
    required int expiryYear,
    required String cvc,
    required String holderName,
  }) async {
    await initialize();
    await _simulateLatency();

    final cleaned = number.replaceAll(RegExp(r'\s'), '');
    if (cleaned.length < 12) {
      throw Exception('Numéro de carte invalide.');
    }
    if (cvc.length < 3) {
      throw Exception('CVC invalide.');
    }

    final brand = CardBrand.fromNumber(cleaned);
    final method = PaymentMethodModel(
      id: 'pm_${DateTime.now().millisecondsSinceEpoch}',
      brand: brand.name,
      last4: cleaned.substring(cleaned.length - 4),
      expiryMonth: expiryMonth,
      expiryYear: expiryYear,
      holderName: holderName,
      isDefault: _methods.isEmpty,
      createdAt: DateTime.now().toIso8601String(),
    );

    _methods = [..._methods, method];
    await _persistMethods();
    _emitMethods();
    return method.toEntity();
  }

  Future<void> removeMethod(String id) async {
    await initialize();
    await _simulateLatency();
    _methods = _methods.where((m) => m.id != id).toList();
    if (_methods.isNotEmpty && !_methods.any((m) => m.isDefault)) {
      _methods[0] = PaymentMethodModel(
        id: _methods[0].id,
        brand: _methods[0].brand,
        last4: _methods[0].last4,
        expiryMonth: _methods[0].expiryMonth,
        expiryYear: _methods[0].expiryYear,
        holderName: _methods[0].holderName,
        isDefault: true,
        createdAt: _methods[0].createdAt,
      );
    }
    await _persistMethods();
    _emitMethods();
  }

  Future<void> setDefault(String id) async {
    await initialize();
    await _simulateLatency();
    _methods = _methods
        .map(
          (m) => PaymentMethodModel(
            id: m.id,
            brand: m.brand,
            last4: m.last4,
            expiryMonth: m.expiryMonth,
            expiryYear: m.expiryYear,
            holderName: m.holderName,
            isDefault: m.id == id,
            createdAt: m.createdAt,
          ),
        )
        .toList();
    await _persistMethods();
    _emitMethods();
  }

  // ─── Paiement ──────────────────────────────────────
  Future<InvoiceModel> createIntent({
    required double amount,
    required String currency,
    required String paymentMethodId,
    String? rideId,
  }) async {
    await initialize();
    await _simulateLatency();

    final method = _methods.firstWhere(
      (m) => m.id == paymentMethodId,
      orElse: () => throw Exception('Carte introuvable.'),
    );

    // Simulation refus : numéro finissant par "0000"
    final shouldFail = method.last4 == '0000';

    final ref = 'INV-${DateTime.now().millisecondsSinceEpoch}';
    final invoice = InvoiceModel(
      id: 'inv_${DateTime.now().microsecondsSinceEpoch}',
      reference: ref,
      amount: amount,
      currency: currency,
      status: shouldFail ? 'failed' : 'paid',
      issuedAt: DateTime.now().toIso8601String(),
      lines: [
        InvoiceLineModel(label: 'Course LUXORA', amount: amount),
      ],
      paymentMethodId: paymentMethodId,
      rideId: rideId,
    );

    _invoices = [invoice, ..._invoices];
    await _persistInvoices();
    _emitInvoices();

    return invoice;
  }

  // ─── Helpers ───────────────────────────────────────
  Future<void> _simulateLatency() async {
    final ms = 400 + Random().nextInt(400);
    await Future<void>.delayed(Duration(milliseconds: ms));
  }

  List<T> _decodeList<T>(
    String? raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<void> _persistMethods() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kMethodsKey,
      jsonEncode(_methods.map((m) => m.toJson()).toList()),
    );
  }

  Future<void> _persistInvoices() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kInvoicesKey,
      jsonEncode(_invoices.map((i) => i.toJson()).toList()),
    );
  }

  void _emitMethods() {
    if (!_methodsController.isClosed) {
      _methodsController.add(_methods.map((m) => m.toEntity()).toList());
    }
  }

  void _emitInvoices() {
    if (!_invoicesController.isClosed) {
      _invoicesController.add(List.unmodifiable(_invoices));
    }
  }

  Future<void> dispose() async {
    await _methodsController.close();
    await _invoicesController.close();
  }
}
