import 'package:equatable/equatable.dart';

class RideRequest extends Equatable {
  const RideRequest({
    required this.bookingId,
    required this.clientId,
    required this.pickupAddress,
    required this.destinationAddress,
    required this.estimatedPrice,
    required this.requestedAt,
    this.vehicleId,
    this.distanceKm,
    this.durationMin,
    this.clientName,
    this.quotedPrice,
    this.offerPercent,
    this.commissionRate = 0.15,
    this.declinedBy = const [],
    this.preferences = const [],
  });

  final String bookingId;
  final String clientId;
  final String pickupAddress;
  final String destinationAddress;
  final double estimatedPrice;
  final DateTime requestedAt;
  final String? vehicleId;
  final double? distanceKm;
  final int? durationMin;
  final String? clientName;
  final double? quotedPrice;
  final int? offerPercent;
  final List<String> declinedBy;
  final double commissionRate;
  final List<String> preferences;

  @override
  List<Object?> get props => [bookingId, clientId, requestedAt];
}
