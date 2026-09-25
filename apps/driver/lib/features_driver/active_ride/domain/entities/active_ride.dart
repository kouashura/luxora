import 'package:equatable/equatable.dart';

enum ActiveRideStatus {
  accepted('Course acceptée'),
  driverArriving('En route vers le client'),
  arrived('Arrivé au point de départ'),
  inProgress('Course en cours'),
  completed('Course terminée');

  const ActiveRideStatus(this.label);
  final String label;
}

class ActiveRide extends Equatable {
  const ActiveRide({
    required this.bookingId,
    required this.clientId,
    required this.pickupAddress,
    required this.destinationAddress,
    required this.estimatedPrice,
    required this.status,
    this.clientName,
    this.clientPhone,
    this.distanceKm,
    this.durationMin,
    this.acceptedAt,
  });

  final String bookingId;
  final String clientId;
  final String pickupAddress;
  final String destinationAddress;
  final double estimatedPrice;
  final ActiveRideStatus status;
  final String? clientName;
  final String? clientPhone;
  final double? distanceKm;
  final int? durationMin;
  final DateTime? acceptedAt;

  @override
  List<Object?> get props => [bookingId, status];
}
