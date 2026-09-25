import 'package:equatable/equatable.dart';

/// Statut d'une facture.
enum InvoiceStatus {
  pending('En attente'),
  paid('Payée'),
  failed('Échouée'),
  refunded('Remboursée');

  const InvoiceStatus(this.label);
  final String label;
}

/// Ligne de facture (ex : course, option, taxe).
class InvoiceLine extends Equatable {
  const InvoiceLine({
    required this.label,
    required this.amount,
  });

  final String label;
  final double amount;

  @override
  List<Object?> get props => [label, amount];
}

/// Facture LUXORA.
class Invoice extends Equatable {
  const Invoice({
    required this.id,
    required this.reference,
    required this.amount,
    required this.currency,
    required this.status,
    required this.issuedAt,
    this.lines = const [],
    this.paymentMethodId,
    this.rideId,
  });

  final String id;
  final String reference;
  final double amount;
  final String currency;
  final InvoiceStatus status;
  final DateTime issuedAt;
  final List<InvoiceLine> lines;
  final String? paymentMethodId;
  final String? rideId;

  bool get isPaid => status == InvoiceStatus.paid;

  String get formattedAmount {
    final symbol = currency == 'EUR' ? '€' : 'FCFA';
    if (currency == 'EUR') return '${amount.toStringAsFixed(2)} $symbol';
    return '${amount.toStringAsFixed(0)} $symbol';
  }

  Invoice copyWith({
    String? id,
    String? reference,
    double? amount,
    String? currency,
    InvoiceStatus? status,
    DateTime? issuedAt,
    List<InvoiceLine>? lines,
    String? paymentMethodId,
    String? rideId,
  }) {
    return Invoice(
      id: id ?? this.id,
      reference: reference ?? this.reference,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      status: status ?? this.status,
      issuedAt: issuedAt ?? this.issuedAt,
      lines: lines ?? this.lines,
      paymentMethodId: paymentMethodId ?? this.paymentMethodId,
      rideId: rideId ?? this.rideId,
    );
  }

  @override
  List<Object?> get props => [
        id,
        reference,
        amount,
        currency,
        status,
        issuedAt,
        lines,
        paymentMethodId,
        rideId,
      ];
}
