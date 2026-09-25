import 'package:equatable/equatable.dart';

/// Statut d'une course côté chauffeur.
enum BookingStatus {
  accepted('Acceptée'),
  driverArriving('En route'),
  arrived('Arrivé'),
  inProgress('En cours'),
  completed('Terminée'),
  cancelled('Annulée');

  const BookingStatus(this.label);
  final String label;
}

/// Une course passée du chauffeur.
class DriverBooking extends Equatable {
  const DriverBooking({
    required this.id,
    required this.clientName,
    required this.pickupAddress,
    required this.destinationAddress,
    required this.grossAmount,
    required this.netAmount,
    required this.commission,
    required this.status,
    required this.completedAt,
    this.distanceKm,
    this.durationMin,
    this.vehicleId,
  });

  final String id;
  final String clientName;
  final String pickupAddress;
  final String destinationAddress;
  final double grossAmount;
  final double netAmount;
  final double commission;
  final BookingStatus status;
  final DateTime completedAt;
  final double? distanceKm;
  final int? durationMin;
  final String? vehicleId;

  bool get isCompleted => status == BookingStatus.completed;

  DriverBooking copyWith({
    String? id,
    String? clientName,
    String? pickupAddress,
    String? destinationAddress,
    double? grossAmount,
    double? netAmount,
    double? commission,
    BookingStatus? status,
    DateTime? completedAt,
    double? distanceKm,
    int? durationMin,
    String? vehicleId,
  }) {
    return DriverBooking(
      id: id ?? this.id,
      clientName: clientName ?? this.clientName,
      pickupAddress: pickupAddress ?? this.pickupAddress,
      destinationAddress: destinationAddress ?? this.destinationAddress,
      grossAmount: grossAmount ?? this.grossAmount,
      netAmount: netAmount ?? this.netAmount,
      commission: commission ?? this.commission,
      status: status ?? this.status,
      completedAt: completedAt ?? this.completedAt,
      distanceKm: distanceKm ?? this.distanceKm,
      durationMin: durationMin ?? this.durationMin,
      vehicleId: vehicleId ?? this.vehicleId,
    );
  }

  @override
  List<Object?> get props => [id, status, completedAt];
}

/// Filtre de période pour l'historique.
enum BookingsPeriod {
  today('Aujourd\'hui'),
  week('Cette semaine'),
  month('Ce mois'),
  all('Tout');

  const BookingsPeriod(this.label);
  final String label;
}
