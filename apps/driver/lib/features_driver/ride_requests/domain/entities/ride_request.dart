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

  @override
  List<Object?> get props => [bookingId, clientId, requestedAt];
}
