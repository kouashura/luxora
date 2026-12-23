import 'package:luxora_driver/features_driver/active_ride/domain/offline_rules.dart';
import 'dart:async';
import 'package:luxora_driver/core/services/waze.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/services/providers/driver_location_providers.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';

enum DriverOnlineStatus { offline, online }

@immutable
class DriverStatusState {
  const DriverStatusState({
    this.status = DriverOnlineStatus.offline,
    this.isLoading = false,
    this.error,
    this.lastPosition,
  });

  final DriverOnlineStatus status;
  final bool isLoading;
  final String? error;
  final GeoPoint? lastPosition;

  bool get isOnline => status == DriverOnlineStatus.online;

  DriverStatusState copyWith({
    DriverOnlineStatus? status,
    bool? isLoading,
    String? error,
    GeoPoint? lastPosition,
    bool clearError = false,
  }) {
    return DriverStatusState(
      status: status ?? this.status,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      lastPosition: lastPosition ?? this.lastPosition,
    );
  }
}

class DriverStatusNotifier extends StateNotifier<DriverStatusState> {
  DriverStatusNotifier(this._ref) : super(const DriverStatusState()) {
    _restore();
  }

  final Ref _ref;

  Timer? _heartbeat;

  String? get _uid => _ref.read(firebaseUidProvider);

  /// Tant que le chauffeur est en ligne, la position est rafraîchie même à
  /// l'arrêt : sinon le serveur le croit absent après quelques minutes.
  /// Au démarrage, l'écran doit refléter l'état réel de la fiche : si elle
  /// dit « en ligne », on reprend le suivi de position, sinon le serveur
  /// continuerait d'envoyer des offres à un écran affiché hors ligne.
  Future<void> _restore() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final db = _ref.read(firebaseFirestoreDriverProvider);
      final snap = await db.collection('drivers').doc(uid).get();
      if (!mounted || snap.data()?['isOnline'] != true) return;
      final loc = _ref.read(driverLocationServiceProvider);
      if (!await loc.ensurePermission()) {
        await db.collection('drivers').doc(uid).set(
          {'status': 'offDuty', 'isOnline': false},
          SetOptions(merge: true),
        );
        return;
      }
      if (!mounted) return;
      loc.startTracking(uid);
      _startHeartbeat(uid);
      state = state.copyWith(status: DriverOnlineStatus.online);
    } catch (_) {}
  }

  void _startHeartbeat(String uid) {
    _heartbeat?.cancel();
    Future<void> beat() async {
      try {
        final pos = await _ref
            .read(driverLocationServiceProvider)
            .getCurrentPosition()
            .timeout(const Duration(seconds: 8));
        if (pos == null) return;
        await _ref
            .read(firebaseFirestoreDriverProvider)
            .collection('drivers')
            .doc(uid)
            .set(
          {
            'location': GeoPoint(pos.latitude, pos.longitude),
            'locationUpdatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      } catch (_) {}
    }

    _heartbeat = Timer.periodic(const Duration(seconds: 45), (_) => beat());
  }

  @override
  void dispose() {
    _heartbeat?.cancel();
    super.dispose();
  }

  Future<void> toggle() async {
    if (state.isOnline) {
      await goOffline();
    } else {
      await goOnline();
    }
  }

  Future<void> goOnline() async {
    final uid = _uid;
    if (uid == null) {
      state = state.copyWith(error: 'Utilisateur non connecté.');
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);

    // Vérifier le solde du portefeuille
    final wallet = _ref.read(walletProvider).valueOrNull;
    if (wallet != null && wallet.isLow) {
      state = state.copyWith(
        isLoading: false,
        error: 'Solde insuffisant (${wallet.balance.toStringAsFixed(0)} F). '
            'Rechargez votre portefeuille.',
      );
      return;
    }

    // Waze obligatoire pour le guidage pendant les courses (Android).
    if (defaultTargetPlatform == TargetPlatform.android && !await wazeInstalled()) {
      state = state.copyWith(
        isLoading: false,
        error: 'Installez Waze pour passer en ligne : il sert au guidage '
            'pendant les courses. Le Play Store vient de s\'ouvrir.',
      );
      unawaited(installWaze());
      return;
    }

    try {
      final locationService = _ref.read(driverLocationServiceProvider);
      final ok = await locationService.ensurePermission();

      if (!ok) {
        state = state.copyWith(
          isLoading: false,
          error: 'Permission GPS refusée.',
        );
        return;
      }

      final pos = await locationService.getCurrentPosition();

      await _ref
          .read(firebaseFirestoreDriverProvider)
          .collection('drivers')
          .doc(uid)
          .set(
        {
          'status': 'available',
          'isOnline': true,
          'onlineAt': FieldValue.serverTimestamp(),
          if (pos != null)
            'location': GeoPoint(pos.latitude, pos.longitude),
        },
        SetOptions(merge: true),
      );

      locationService.startTracking(uid);
      _startHeartbeat(uid);

      state = state.copyWith(
        isLoading: false,
        status: DriverOnlineStatus.online,
        lastPosition:
            pos != null ? GeoPoint(pos.latitude, pos.longitude) : null,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Erreur : $e');
    }
  }

  /// Hors ligne = toute course active ou réservée est annulée (obligatoire).
  /// Si l'annulation échoue, l'exception empêche le passage hors ligne.
  Future<void> _cancelActiveRides(String uid) async {
    final db = _ref.read(firebaseFirestoreDriverProvider);
    final snap = await db
        .collection('bookings')
        .where('driverId', isEqualTo: uid)
        .where('status', whereIn: kOfflineReleaseStatuses)
        .get();
    if (snap.docs.isEmpty) return;
    final batch = db.batch();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {
        'status': 'pending',
        'declinedBy': FieldValue.arrayUnion([doc.data()['driverId']]),
        'lastDriverCancelReason': 'driver_offline',
        'lastDriverCancelledAt': FieldValue.serverTimestamp(),
        'driverId': FieldValue.delete(),
        'driverName': FieldValue.delete(),
        'driverPhone': FieldValue.delete(),
        'driverVehicle': FieldValue.delete(),
        'driverPlate': FieldValue.delete(),
        'driverRating': FieldValue.delete(),
        'driverLocation': FieldValue.delete(),
        'driverLocationUpdatedAt': FieldValue.delete(),
        'acceptedAt': FieldValue.delete(),
        'arrivedAt': FieldValue.delete(),
      });
    }
    await batch.commit();
  }

  Future<bool> _hasPassengerOnBoard(String uid) async {
    try {
      final r = await _ref
          .read(firebaseFirestoreDriverProvider)
          .collection('bookings')
          .where('driverId', isEqualTo: uid)
          .where('status', isEqualTo: 'in_progress')
          .limit(1)
          .get();
      return r.docs.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<void> goOffline() async {
    final uid = _uid;
    if (uid == null) return;

    state = state.copyWith(isLoading: true, clearError: true);

    if (await _hasPassengerOnBoard(uid)) {
      state = state.copyWith(
        isLoading: false,
        error: 'Un client est à bord : terminez la course avant de passer hors ligne.',
      );
      return;
    }

    try {
      await _cancelActiveRides(uid);
      _ref.read(driverLocationServiceProvider).stopTracking();
      _heartbeat?.cancel();

      await _ref
          .read(firebaseFirestoreDriverProvider)
          .collection('drivers')
          .doc(uid)
          .set(
        {
          'status': 'offDuty',
          'isOnline': false,
          'offlineAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      state = state.copyWith(
        isLoading: false,
        status: DriverOnlineStatus.offline,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Erreur : $e');
    }
  }
}

final driverStatusProvider =
    StateNotifierProvider<DriverStatusNotifier, DriverStatusState>((ref) {
  return DriverStatusNotifier(ref);
});
