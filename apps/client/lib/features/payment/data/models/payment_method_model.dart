import '../../domain/entities/payment_method.dart';

/// Modèle sérialisable d'un moyen de paiement.
class PaymentMethodModel {
  const PaymentMethodModel({
    required this.id,
    required this.brand,
    required this.last4,
    required this.expiryMonth,
    required this.expiryYear,
    required this.holderName,
    required this.isDefault,
    required this.createdAt,
  });

  final String id;
  final String brand;
  final String last4;
  final int expiryMonth;
  final int expiryYear;
  final String holderName;
  final bool isDefault;
  final String createdAt;

  factory PaymentMethodModel.fromJson(Map<String, dynamic> json) {
    return PaymentMethodModel(
      id: json['id'] as String,
      brand: json['brand'] as String,
      last4: json['last4'] as String,
      expiryMonth: json['expiryMonth'] as int,
      expiryYear: json['expiryYear'] as int,
      holderName: json['holderName'] as String,
      isDefault: json['isDefault'] as bool? ?? false,
      createdAt: json['createdAt'] as String,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'brand': brand,
        'last4': last4,
        'expiryMonth': expiryMonth,
        'expiryYear': expiryYear,
        'holderName': holderName,
        'isDefault': isDefault,
        'createdAt': createdAt,
      };

  PaymentMethod toEntity() => PaymentMethod(
        id: id,
        brand: CardBrand.values.firstWhere(
          (b) => b.name == brand,
          orElse: () => CardBrand.unknown,
        ),
        last4: last4,
        expiryMonth: expiryMonth,
        expiryYear: expiryYear,
        holderName: holderName,
        isDefault: isDefault,
        createdAt: DateTime.parse(createdAt),
      );

  factory PaymentMethodModel.fromEntity(PaymentMethod m) {
    return PaymentMethodModel(
      id: m.id,
      brand: m.brand.name,
      last4: m.last4,
      expiryMonth: m.expiryMonth,
      expiryYear: m.expiryYear,
      holderName: m.holderName,
      isDefault: m.isDefault,
      createdAt: (m.createdAt ?? DateTime.now()).toIso8601String(),
    );
  }
}
