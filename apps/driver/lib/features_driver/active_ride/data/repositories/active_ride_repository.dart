import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../domain/entities/active_ride.dart';
import '../../domain/pause_rules.dart';
import '../../../wallet/data/repositories/wallet_repository.dart';
import '../../../../core/network/rides_api.dart';

// ── Réglages du prix d'une course arrêtée avant la destination ──
/// En dessous de cette distance restante, la course est considérée arrivée.
const double kArrivalToleranceM = 150;

/// Part minimale du prix annoncé (équivalent d'une prise en charge).
const double kPartialMinShare = 0.25;

/// Arrondi du prix, en francs.
const double kPriceRounding = 50;

class PartialFare {
  const PartialFare(this.price, this.billedM);
  final double price;
  final double billedM;
}

class EarlyEndInfo {
  const EarlyEndInfo({
    required this.remainingMeters,
    required this.traveledMeters,
    required this.fare,
    this.plannedKm = 0,
  });
  final double plannedKm;
  final double remainingMeters;
  final double traveledMeters;
  final PartialFare fare;
}

/// Renvoie le prix recalculé, ou null si la course est arrivée (prix complet).
/// Distance facturée = min(distance roulée, distance avancée vers la
/// destination) : rouler dans le mauvais sens ne coûte rien au client.
PartialFare? computePartialFare({
  required double fullPrice,
  required double plannedKm,
  required double remainingM,
  required double traveledM,
}) {
  if (plannedKm < 0.2 || fullPrice <= 0) return null;
  if (remainingM <= kArrivalToleranceM) return null;
  final plannedM = plannedKm * 1000;
  final progressM = (plannedM - remainingM).clamp(0.0, plannedM).toDouble();
  final billedM = traveledM > 0 ? min(traveledM, progressM) : progressM;
  final share =
      (billedM / plannedM).clamp(kPartialMinShare, 1.0).toDouble();
  final rounded = (fullPrice * share / kPriceRounding).round() * kPriceRounding;
  return PartialFare(min(fullPrice, rounded), billedM);
}

class ActiveRideRepository {
  ActiveRideRepository(this._firestore, this._walletRepo);

  /// Posé par l'écran juste avant completeRide() quand le chauffeur termine
  /// avant la destination.
  static final Map<String, EarlyEndInfo> pendingEnd = {};

  final FirebaseFirestore _firestore;
  final WalletRepository _walletRepo;

  Stream<ActiveRide?> watchActiveRide(String driverId) {
    return _firestore
        .collection('bookings')
        .where('driverId', isEqualTo: driverId)
        .where('status', whereIn: [
          'accepted',
          'driver_arriving',
          'arrived',
          'waiting',
          'in_progress',
        ])
        .snapshots()
        .map((snap) {
          if (snap.docs.isEmpty) return null;
          final docs = [...snap.docs]..sort((a, b) {
              final ta = (a.data()['acceptedAt'] as Timestamp?)
                      ?.millisecondsSinceEpoch ??
                  0;
              final tb = (b.data()['acceptedAt'] as Timestamp?)
                      ?.millisecondsSinceEpoch ??
                  0;
              return tb.compareTo(ta);
            });
          return _fromDoc(docs.first);
        });
  }

  /// Accepte une course et initialise la position du chauffeur.
  Future<void> acceptRide({
    required String bookingId,
    required String driverId,
    required double latitude,
    required double longitude,
  }) async {
    await _firestore.collection('bookings').doc(bookingId).set(
      {
        'driverId': driverId,
        'status': 'accepted',
        'acceptedAt': FieldValue.serverTimestamp(),
        'driverLocation': GeoPoint(latitude, longitude),
        'driverLocationUpdatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<void> updateStatus({
    required String bookingId,
    required ActiveRideStatus status,
  }) async {
    await _firestore.collection('bookings').doc(bookingId).update({
      'status': _statusToFirestore(status),
      'updatedAt': FieldValue.serverTimestamp(),
      if (status == ActiveRideStatus.inProgress)
        'waitingEndedAt': FieldValue.serverTimestamp(),
      if (status == ActiveRideStatus.arrived)
        'arrivedAt': FieldValue.serverTimestamp(),
      if (status == ActiveRideStatus.arrived)
        'waitingStartedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Le serveur calcule le prix final et la commission (le chauffeur ne les écrit plus).
  Future<void> completeRide(String bookingId) async {
    await RidesApi().complete(bookingId);
    pendingEnd.remove(bookingId);
  }

  String _statusToFirestore(ActiveRideStatus status) {
    switch (status) {
      case ActiveRideStatus.accepted:
        return 'accepted';
      case ActiveRideStatus.driverArriving:
        return 'driver_arriving';
      case ActiveRideStatus.arrived:
        return 'arrived';
      case ActiveRideStatus.waiting:
        return 'waiting';
      case ActiveRideStatus.inProgress:
        return 'in_progress';
      case ActiveRideStatus.completed:
        return 'completed';
    }
  }

  ActiveRideStatus _statusFromFirestore(String? value) {
    switch (value) {
      case 'accepted':
        return ActiveRideStatus.accepted;
      case 'driver_arriving':
        return ActiveRideStatus.driverArriving;
      case 'arrived':
        return ActiveRideStatus.arrived;
      case 'waiting':
        return ActiveRideStatus.waiting;
      case 'in_progress':
        return ActiveRideStatus.inProgress;
      case 'completed':
        return ActiveRideStatus.completed;
      default:
        return ActiveRideStatus.accepted;
    }
  }

  LatLng? _ll(dynamic v) {
    if (v is GeoPoint) return LatLng(v.latitude, v.longitude);
    if (v is Map) {
      final la = (v['latitude'] ?? v['lat']) as num?;
      final ln = (v['longitude'] ?? v['lng'] ?? v['lon']) as num?;
      if (la != null && ln != null) {
        return LatLng(la.toDouble(), ln.toDouble());
      }
    }
    return null;
  }

  List<RideStop> _stops(dynamic v) {
    if (v is! List) return const [];
    final out = <RideStop>[];
    for (final s in v) {
      if (s is! Map) continue;
      final p = _ll(s);
      if (p == null) continue;
      final at = s['arrivedAt'];
      out.add(RideStop(
        label: (s['label'] as String?) ?? 'Arrêt',
        latLng: p,
        done: s['status'] == 'done',
        arrivedAt: at is num ? DateTime.fromMillisecondsSinceEpoch(at.toInt()) : null,
      ));
    }
    return out;
  }

  ActiveRide _fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final destKeys = data.keys
        .where((k) =>
            k.toLowerCase().contains('dest') ||
            k.toLowerCase().contains('drop'))
        .map((k) => '$k=${data[k]}')
        .join(' | ');
    if (data['destinationLocation'] == null) {
      debugPrint('DESTINATION MANQUANTE ${doc.id} $destKeys');
    }
    return ActiveRide(
      bookingId: doc.id,
      clientId: data['clientId'] as String? ?? '',
      // Course pour un proche : le chauffeur voit et appelle le passager.
      clientName: (data['passengerName'] as String?) != null
          ? '${data['passengerName']} (pour ${data['clientName'] ?? 'un client'})'
          : data['clientName'] as String?,
      clientPhone: (data['passengerPhone'] as String?) ??
          data['clientPhone'] as String?,
      pickupAddress: data['pickupAddress'] as String? ??
          data['pickup'] as String? ??
          'Adresse inconnue',
      destinationAddress: data['destinationAddress'] as String? ??
          data['destination'] as String? ??
          'Destination inconnue',
      estimatedPrice: (data['estimatedPrice'] as num?)?.toDouble() ?? 0.0,
      status: _statusFromFirestore(data['status'] as String?),
      distanceKm: (data['distanceKm'] as num?)?.toDouble(),
      durationMin: (data['durationMin'] as num?)?.toInt(),
      acceptedAt: (data['acceptedAt'] as Timestamp?)?.toDate(),
      waitingStartedAt: (data['waitingStartedAt'] as Timestamp?)?.toDate(),
      waitingMinutes: (data['waitingMinutes'] as num?)?.toInt(),
      waitingCost: (data['waitingCost'] as num?)?.toDouble(),
      finalPrice: (data['finalPrice'] as num?)?.toDouble(),
      pickupLatLng: _ll(data['pickupLocation']),
      destinationLatLng: _ll(data['destinationLocation'] ??
          data['destinationLatLng'] ??
          data['destinationGeo'] ??
          data['destinationCoordinates'] ??
          data['dropoffLocation']) ??
          (data['destinationLat'] is num && data['destinationLng'] is num
              ? LatLng((data['destinationLat'] as num).toDouble(),
                  (data['destinationLng'] as num).toDouble())
              : null),
      driverLatLng: _ll(data['driverLocation']),
      stops: _stops(data['stops']),
      preferences: ((data['preferences'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}
