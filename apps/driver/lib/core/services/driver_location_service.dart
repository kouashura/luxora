import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Service de géolocalisation chauffeur.
class DriverLocationService {
  DriverLocationService(this._firestore);

  final FirebaseFirestore _firestore;
  StreamSubscription<Position>? _positionSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _bookingSub;
  String? _currentBookingId;

  // Distance réellement parcourue pendant la course (statut in_progress).
  String? _bookingStatus;
  Position? _lastCounted;
  double _traveledMeters = 0;
  double _unsavedMeters = 0;
  DateTime _lastFlush = DateTime.now();

  /// Mètres parcourus depuis le début de la course en cours.
  double get traveledMeters => _traveledMeters;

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
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 4),
      );
    } catch (_) {
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  /// Écoute le statut de la course et récupère la distance déjà sauvegardée
  /// (reprise si l'app est relancée pendant une course).
  void _bindBooking(String? bookingId) {
    _bookingSub?.cancel();
    _bookingSub = null;
    _bookingStatus = null;
    _lastCounted = null;
    _traveledMeters = 0;
    _unsavedMeters = 0;
    if (bookingId == null || bookingId.isEmpty) return;
    _bookingSub = _firestore
        .collection('bookings')
        .doc(bookingId)
        .snapshots()
        .listen((snap) {
      final data = snap.data();
      if (data == null) return;
      final status = data['status'] as String?;
      if (status != 'in_progress') _lastCounted = null;
      _bookingStatus = status;
      final saved = (data['traveledMeters'] as num?)?.toDouble() ?? 0;
      if (saved > _traveledMeters) _traveledMeters = saved;
    }, onError: (_) {});
  }

  void _countDistance(Position p) {
    final id = _currentBookingId;
    if (id == null || id.isEmpty || _bookingStatus != 'in_progress') return;
    if (p.accuracy > 40) return;
    final last = _lastCounted;
    _lastCounted = p;
    if (last == null) return;
    final d = Geolocator.distanceBetween(
        last.latitude, last.longitude, p.latitude, p.longitude);
    if (d < 5 || d > 2000) return; // bruit GPS ou saut aberrant
    _traveledMeters += d;
    _unsavedMeters += d;
    if (_unsavedMeters >= 150 ||
        DateTime.now().difference(_lastFlush).inSeconds >= 30) {
      _flush(id);
    }
  }

  // Écriture séparée : un refus de règle ne doit jamais bloquer driverLocation.
  Future<void> _flush(String bookingId) async {
    _unsavedMeters = 0;
    _lastFlush = DateTime.now();
    try {
      await _firestore
          .collection('bookings')
          .doc(bookingId)
          .update({'traveledMeters': _traveledMeters});
    } catch (_) {}
  }

  /// Démarre le tracking GPS.
  ///
  /// [uid] : uid Firebase du chauffeur.
  /// [bookingId] : ID de la course active (optionnel).
  void startTracking(String uid, {String? bookingId}) {
    stopTracking();
    _currentBookingId = bookingId;
    _bindBooking(bookingId);

    final LocationSettings settings =
        defaultTargetPlatform == TargetPlatform.android
            ? AndroidSettings(
                accuracy: LocationAccuracy.high,
                distanceFilter: 20,
                intervalDuration: const Duration(seconds: 5),
                foregroundNotificationConfig:
                    const ForegroundNotificationConfig(
                  notificationTitle: 'Luxora Driver',
                  notificationText: 'Localisation active',
                  enableWakeLock: true,
                ),
              )
            : const LocationSettings(
                accuracy: LocationAccuracy.high,
                distanceFilter: 20,
              );

    _positionSub = Geolocator.getPositionStream(
      locationSettings: settings,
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
      _countDistance(position);
    });
  }

  /// Met à jour le booking en cours sans redémarrer le tracking.
  void updateBookingId(String? bookingId) {
    if (bookingId == _currentBookingId) return;
    _currentBookingId = bookingId;
    _bindBooking(bookingId);
  }

  void stopTracking() {
    _positionSub?.cancel();
    _positionSub = null;
    _bookingSub?.cancel();
    _bookingSub = null;
    _currentBookingId = null;
    _bookingStatus = null;
    _lastCounted = null;
  }

  Future<void> dispose() async {
    await _positionSub?.cancel();
    _positionSub = null;
    await _bookingSub?.cancel();
    _bookingSub = null;
    _currentBookingId = null;
  }
}
