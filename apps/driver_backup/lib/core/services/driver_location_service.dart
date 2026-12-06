import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

/// Service de géolocalisation chauffeur.
class DriverLocationService {
  DriverLocationService(this._firestore);

  final FirebaseFirestore _firestore;
  StreamSubscription<Position>? _positionSub;
  String? _currentBookingId;

  Future<bool> ensurePermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return false;
    }
    return true;
  }

  Future<Position?> getCurrentPosition() async {
    try {
      final ok = await ensurePermission();
      if (!ok) return null;
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  /// Démarre le tracking GPS.
  ///
  /// [uid] : uid Firebase du chauffeur.
  /// [bookingId] : ID de la course active (optionnel).
  ///   Si fourni, la position est aussi écrite dans
  ///   `bookings/{bookingId}.driverLocation` pour que le client
  ///   voie le chauffeur en temps réel.
  void startTracking(String uid, {String? bookingId}) {
    stopTracking();
    _currentBookingId = bookingId;

    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 20,
      ),
    ).listen((position) async {
      try {
        final geoPoint = GeoPoint(position.latitude, position.longitude);
        final timestamp = FieldValue.serverTimestamp();

        // 1. Position globale du chauffeur
        await _firestore.collection('drivers').doc(uid).set(
          {
            'location': geoPoint,
            'locationUpdatedAt': timestamp,
          },
          SetOptions(merge: true),
        );

        // 2. Position pour la course active (client)
        final bookingId = _currentBookingId;
        if (bookingId != null && bookingId.isNotEmpty) {
          await _firestore.collection('bookings').doc(bookingId).set(
            {
              'driverLocation': geoPoint,
              'driverLocationUpdatedAt': timestamp,
            },
            SetOptions(merge: true),
          );
        }
      } catch (_) {}
    });
  }

  /// Met à jour le booking en cours sans redémarrer le tracking.
  void updateBookingId(String? bookingId) {
    _currentBookingId = bookingId;
  }

  void stopTracking() {
    _positionSub?.cancel();
    _positionSub = null;
    _currentBookingId = null;
  }

  Future<void> dispose() async {
    await _positionSub?.cancel();
    _positionSub = null;
    _currentBookingId = null;
  }
}
