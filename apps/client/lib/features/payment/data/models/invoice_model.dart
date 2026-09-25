import '../../domain/entities/invoice.dart';

class InvoiceLineModel {
  const InvoiceLineModel({required this.label, required this.amount});

  final String label;
  final double amount;

  factory InvoiceLineModel.fromJson(Map<String, dynamic> json) =>
      InvoiceLineModel(
        label: json['label'] as String,
        amount: (json['amount'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {'label': label, 'amount': amount};

  InvoiceLine toEntity() => InvoiceLine(label: label, amount: amount);

  factory InvoiceLineModel.fromEntity(InvoiceLine l) =>
      InvoiceLineModel(label: l.label, amount: l.amount);
}

class InvoiceModel {
  const InvoiceModel({
    required this.id,
    required this.reference,
    required this.amount,
    required this.currency,
    required this.status,
    required this.issuedAt,
    required this.lines,
    this.paymentMethodId,
    this.rideId,
  });

  final String id;
  final String reference;
  final double amount;
  final String currency;
  final String status;
  final String issuedAt;
  final List<InvoiceLineModel> lines;
  final String? paymentMethodId;
  final String? rideId;

  factory InvoiceModel.fromJson(Map<String, dynamic> json) {
    return InvoiceModel(
      id: json['id'] as String,
      reference: json['reference'] as String,
      amount: (json['amount'] as num).toDouble(),
      currency: json['currency'] as String,
      status: json['status'] as String,
      issuedAt: json['issuedAt'] as String,
      lines: (json['lines'] as List<dynamic>? ?? [])
          .map((e) => InvoiceLineModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      paymentMethodId: json['paymentMethodId'] as String?,
      rideId: json['rideId'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'reference': reference,
        'amount': amount,
        'currency': currency,
        'status': status,
        'issuedAt': issuedAt,
        'lines': lines.map((e) => e.toJson()).toList(),
        'paymentMethodId': paymentMethodId,
        'rideId': rideId,
      };

  Invoice toEntity() => Invoice(
        id: id,
        reference: reference,
        amount: amount,
        currency: currency,
        status: InvoiceStatus.values.firstWhere(
          (s) => s.name == status,
          orElse: () => InvoiceStatus.pending,
        ),
        issuedAt: DateTime.parse(issuedAt),
        lines: lines.map((e) => e.toEntity()).toList(),
        paymentMethodId: paymentMethodId,
        rideId: rideId,
      );

  factory InvoiceModel.fromEntity(Invoice i) => InvoiceModel(
        id: i.id,
        reference: i.reference,
        amount: i.amount,
        currency: i.currency,
        status: i.status.name,
        issuedAt: i.issuedAt.toIso8601String(),
        lines: i.lines.map(InvoiceLineModel.fromEntity).toList(),
        paymentMethodId: i.paymentMethodId,
        rideId: i.rideId,
      );
}
