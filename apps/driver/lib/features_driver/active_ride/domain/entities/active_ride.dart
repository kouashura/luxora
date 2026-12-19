import 'package:equatable/equatable.dart';
import 'package:latlong2/latlong.dart';

enum ActiveRideStatus {
  accepted('Course acceptée'),
  driverArriving('En route vers le client'),
  arrived('Arrivé au point de départ'),
  waiting('Client en attente'),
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
    this.waitingStartedAt,
    this.waitingMinutes,
    this.waitingCost,
    this.finalPrice,
    this.pickupLatLng,
    this.destinationLatLng,
    this.driverLatLng,
    this.preferences = const [],
    this.stops = const [],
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

  /// Date/heure à laquelle le client a cliqué "OK, je suis là".
  final DateTime? waitingStartedAt;

  /// Nombre de minutes d'attente facturées.
  final int? waitingMinutes;

  /// Coût de l'attente (500 F/min après 3 min gratuites).
  final double? waitingCost;

  /// Prix final = course + attente.
  final double? finalPrice;

  final LatLng? pickupLatLng;
  final LatLng? destinationLatLng;
  final LatLng? driverLatLng;
  final List<String> preferences;

  /// Arrêts intermédiaires, dans l'ordre.
  final List<RideStop> stops;

  /// Prochain arrêt à faire (null si tous faits ou aucun).
  RideStop? get nextStop {
    for (final s in stops) {
      if (!s.done) return s;
    }
    return null;
  }

  int get nextStopIndex => stops.indexWhere((s) => !s.done);

  ActiveRide withDestination(LatLng d) => ActiveRide(
        bookingId: bookingId,
        clientId: clientId,
        pickupAddress: pickupAddress,
        destinationAddress: destinationAddress,
        estimatedPrice: estimatedPrice,
        status: status,
        clientName: clientName,
        clientPhone: clientPhone,
        distanceKm: distanceKm,
        durationMin: durationMin,
        acceptedAt: acceptedAt,
        waitingStartedAt: waitingStartedAt,
        waitingMinutes: waitingMinutes,
        waitingCost: waitingCost,
        finalPrice: finalPrice,
        pickupLatLng: pickupLatLng,
        destinationLatLng: d,
        driverLatLng: driverLatLng,
        preferences: preferences,
        stops: stops,
      );

  @override
  List<Object?> get props => [
        bookingId,
        status,
        waitingStartedAt,
        finalPrice,
        pickupLatLng,
        destinationLatLng,
        driverLatLng,
        stops,
      ];
}

/// Arrêt intermédiaire d'une course.
class RideStop extends Equatable {
  const RideStop({
    required this.label,
    required this.latLng,
    this.done = false,
    this.arrivedAt,
  });

  final String label;
  final LatLng latLng;
  final bool done;
  final DateTime? arrivedAt;

  @override
  List<Object?> get props => [label, latLng, done, arrivedAt];
}
