import 'package:equatable/equatable.dart';

enum EarningStatus {
  pending('En attente'),
  available('Disponible'),
  paidOut('Viré'),
  cancelled('Annulé');

  const EarningStatus(this.label);
  final String label;
}

enum PayoutStatus {
  pending('En cours'),
  processing('Traitement'),
  completed('Complété'),
  failed('Échoué');

  const PayoutStatus(this.label);
  final String label;
}

class Earning extends Equatable {
  const Earning({
    required this.id,
    required this.bookingId,
    required this.grossAmount,
    required this.commissionRate,
    required this.netAmount,
    required this.status,
    required this.completedAt,
    this.currency = 'XOF',
  });

  final String id;
  final String bookingId;
  final double grossAmount;
  final double commissionRate;
  final double netAmount;
  final EarningStatus status;
  final DateTime completedAt;
  final String currency;

  double get commission => grossAmount * commissionRate;

  @override
  List<Object?> get props => [id, bookingId, completedAt];
}

class EarningsSummary extends Equatable {
  const EarningsSummary({
    this.today = 0,
    this.week = 0,
    this.month = 0,
    this.totalEarnings = 0,
    this.totalPayouts = 0,
    this.pendingPayout = 0,
    this.currency = 'XOF',
  });

  final double today;
  final double week;
  final double month;
  final double totalEarnings;
  final double totalPayouts;
  final double pendingPayout;
  final String currency;

  double get balance => totalEarnings - totalPayouts;

  @override
  List<Object?> get props =>
      [today, week, month, totalEarnings, totalPayouts, pendingPayout];
}

class PayoutRequest extends Equatable {
  const PayoutRequest({
    required this.id,
    required this.amount,
    required this.method,
    required this.status,
    required this.requestedAt,
  });

  final String id;
  final double amount;
  final String method;
  final PayoutStatus status;
  final DateTime requestedAt;

  @override
  List<Object?> get props => [id, status, requestedAt];
}
