import 'package:equatable/equatable.dart';

enum PayoutOperator {
  orangeMoney('Orange Money', '🟠'),
  mtnMoney('MTN Money', '🟡'),
  moovMoney('Moov Money', '🔵'),
  wave('Wave', '🌊');

  const PayoutOperator(this.label, this.emoji);
  final String label;
  final String emoji;
}

class PayoutMethod extends Equatable {
  const PayoutMethod({
    required this.operator,
    required this.phoneNumber,
    this.isDefault = false,
  });

  final PayoutOperator operator;
  final String phoneNumber;
  final bool isDefault;

  PayoutMethod copyWith({
    PayoutOperator? operator,
    String? phoneNumber,
    bool? isDefault,
  }) {
    return PayoutMethod(
      operator: operator ?? this.operator,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  @override
  List<Object?> get props => [operator, phoneNumber, isDefault];
}
