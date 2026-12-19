import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import 'booking_provider.dart';

/// État du tracking d'une course active.
class BookingTrackingState extends Equatable {
  const BookingTrackingState({
    this.bookingId,
    this.status = 'pending',
    this.driverId,
    this.driverName,
    this.driverPhone,
    this.driverVehicle,
    this.driverPlate,
    this.driverBrand,
    this.driverColor,
    this.pausedAt,
    this.pauseSeconds = 0,
    this.driverRating,
    this.driverPosition,
    this.estimatedPrice,
    this.finalPrice,
    this.waitingStartedAt,
    this.waitingMinutes,
    this.waitingCost,
    this.distanceKm,
    this.durationMin,
    this.updatedAt,
    this.stops = const [],
  });

  final String? bookingId;
  final String status;
  final String? driverId;
  final String? driverName;
  final String? driverPhone;
  final String? driverVehicle;
  final String? driverPlate;
  final String? driverBrand;
  final String? driverColor;

  /// « Marque Modèle · Couleur » pour l'affichage (null si rien n'est connu).
  String? get vehicleLabel {
    final model = (driverVehicle ?? '').trim();
    final brand = (driverBrand ?? '').trim();
    final color = (driverColor ?? '').trim();
    final name = brand.isNotEmpty &&
            !model.toLowerCase().contains(brand.toLowerCase())
        ? '$brand $model'.trim()
        : model;
    final parts = [name, color].where((e) => e.isNotEmpty).toList();
    return parts.isEmpty ? null : parts.join(' · ');
  }
  final DateTime? pausedAt;
  final int pauseSeconds;
  final double? driverRating;
  final LatLng? driverPosition;
  final double? estimatedPrice;
  final double? finalPrice;

  /// Date/heure à laquelle le client a cliqué "OK, je suis là".
  final DateTime? waitingStartedAt;

  /// Nombre de minutes d'attente facturées.
  final int? waitingMinutes;

  /// Coût de l'attente (500 F/min après 3 min gratuites).
  final double? waitingCost;

  final double? distanceKm;
  final int? durationMin;
  final DateTime? updatedAt;

  /// Arrêts intermédiaires (label, lat, lng, status, arrivedAt).
  final List<Map<String, dynamic>> stops;

  bool get isAccepted => status == 'accepted';
  bool get isDriverArriving => status == 'driver_arriving';
  bool get isArrived => status == 'arrived';
  bool get isWaiting => status == 'waiting';
  bool get isInProgress => status == 'in_progress';
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';

  String get statusLabel {
    switch (status) {
      case 'pending':
        return "Recherche d'un chauffeur";
      case 'accepted':
        return 'Chauffeur en route';
      case 'driver_arriving':
        return 'Votre chauffeur arrive';
      case 'arrived':
        return 'Votre chauffeur est là';
      case 'waiting':
        return 'Vous attendez le chauffeur';
      case 'in_progress':
        return 'Course en cours';
      case 'completed':
        return 'Course terminée';
      case 'cancelled':
        return 'Course annulée';
      default:
        return 'En cours';
    }
  }

  @override
  List<Object?> get props => [
        bookingId,
        status,
        driverId,
        driverPosition,
        finalPrice,
        waitingStartedAt,
        waitingCost,
        pausedAt,
        pauseSeconds,
        stops,
        estimatedPrice,
      ];
}

/// Mappe un DocumentSnapshot Firestore vers BookingTrackingState.
BookingTrackingState? _mapBookingSnap(
  DocumentSnapshot<Map<String, dynamic>> snap,
) {
  if (!snap.exists) return null;
  final data = snap.data() ?? {};

  final locationData = data['driverLocation'];
  LatLng? driverPos;
  if (locationData is GeoPoint) {
    driverPos = LatLng(locationData.latitude, locationData.longitude);
  } else if (locationData is Map) {
    final lat = (locationData['latitude'] as num?)?.toDouble();
    final lng = (locationData['longitude'] as num?)?.toDouble();
    if (lat != null && lng != null) {
      driverPos = LatLng(lat, lng);
    }
  }

  return BookingTrackingState(
    bookingId: snap.id,
    status: ((data['status'] as String?) == 'queued'
        ? 'accepted'
        : (data['status'] as String?)) ??
        'pending',
    driverId: data['driverId'] as String?,
    driverName: data['driverName'] as String?,
    driverPhone: data['driverPhone'] as String?,
    driverVehicle: data['driverVehicle'] as String?,
    driverPlate: data['driverPlate'] as String?,
    driverBrand: data['driverBrand'] as String?,
    driverColor: data['driverColor'] as String?,
    pausedAt: (data['pausedAt'] as Timestamp?)?.toDate(),
    pauseSeconds: (data['pauseSeconds'] as num?)?.toInt() ?? 0,
    driverRating: (data['driverRating'] as num?)?.toDouble(),
    driverPosition: driverPos,
    estimatedPrice: (data['estimatedPrice'] as num?)?.toDouble(),
    finalPrice: (data['finalPrice'] as num?)?.toDouble(),
    waitingStartedAt: (data['waitingStartedAt'] as Timestamp?)?.toDate(),
    waitingMinutes: (data['waitingMinutes'] as num?)?.toInt(),
    waitingCost: (data['waitingCost'] as num?)?.toDouble(),
    distanceKm: (data['distanceKm'] as num?)?.toDouble(),
    durationMin: (data['durationMin'] as num?)?.toInt(),
    updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    stops: ((data['stops'] as List?) ?? const [])
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList(),
  );
}

/// Stream Firestore pour un booking donné.
Stream<BookingTrackingState?> _bookingStream(String bookingId) {
  return FirebaseFirestore.instance
      .collection('bookings')
      .doc(bookingId)
      .snapshots()
      .map(_mapBookingSnap);
}

/// Provider du tracking temps réel d'un booking donné.
final bookingTrackingProvider = StreamProvider.autoDispose
    .family<BookingTrackingState?, String>((ref, bookingId) {
  return _bookingStream(bookingId);
});

/// Provider qui écoute le booking COURANT (ou null si aucun).
/// Utilise ce provider dans l'UI — il gère le cas bookingId == null.
final currentBookingTrackingProvider =
    StreamProvider.autoDispose<BookingTrackingState?>((ref) {
  final bookingId = ref.watch(bookingProvider.select((s) => s.bookingId));
  if (bookingId == null) return Stream.value(null);
  return _bookingStream(bookingId);
});
