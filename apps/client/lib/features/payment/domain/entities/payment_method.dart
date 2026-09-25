import 'package:equatable/equatable.dart';

/// Marque de carte supportée.
enum CardBrand {
  visa('Visa'),
  mastercard('Mastercard'),
  amex('American Express'),
  unknown('Carte');

  const CardBrand(this.label);
  final String label;

  static CardBrand fromNumber(String number) {
    final n = number.replaceAll(RegExp(r'\s'), '');
    if (n.startsWith('4')) return CardBrand.visa;
    if (RegExp(r'^5[1-5]').hasMatch(n)) return CardBrand.mastercard;
    if (RegExp(r'^3[47]').hasMatch(n)) return CardBrand.amex;
    return CardBrand.unknown;
  }
}

/// Moyen de paiement enregistré.
class PaymentMethod extends Equatable {
  const PaymentMethod({
    required this.id,
    required this.brand,
    required this.last4,
    required this.expiryMonth,
    required this.expiryYear,
    required this.holderName,
    this.isDefault = false,
    this.createdAt,
  });

  final String id;
  final CardBrand brand;
  final String last4;
  final int expiryMonth;
  final int expiryYear;
  final String holderName;
  final bool isDefault;
  final DateTime? createdAt;

  bool get isExpired {
    final now = DateTime.now();
    return DateTime(expiryYear, expiryMonth + 1)
        .isBefore(DateTime(now.year, now.month));
  }

  String get maskedNumber => '•••• •••• •••• $last4';

  String get expiryLabel =>
      '${expiryMonth.toString().padLeft(2, '0')}/${expiryYear.toString().substring(2)}';

  PaymentMethod copyWith({
    String? id,
    CardBrand? brand,
    String? last4,
    int? expiryMonth,
    int? expiryYear,
    String? holderName,
    bool? isDefault,
    DateTime? createdAt,
  }) {
    return PaymentMethod(
      id: id ?? this.id,
      brand: brand ?? this.brand,
      last4: last4 ?? this.last4,
      expiryMonth: expiryMonth ?? this.expiryMonth,
      expiryYear: expiryYear ?? this.expiryYear,
      holderName: holderName ?? this.holderName,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        brand,
        last4,
        expiryMonth,
        expiryYear,
        holderName,
        isDefault,
        createdAt,
      ];
}
