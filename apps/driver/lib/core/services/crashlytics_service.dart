import 'dart:developer' as dev;

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../config/env.dart';

/// Service Crashlytics LUXORA — wrapper Firebase Crashlytics.
class CrashlyticsService {
  CrashlyticsService({
    FirebaseCrashlytics? crashlytics,
    this.enabled = true,
  }) : _crashlytics = crashlytics;

  final FirebaseCrashlytics? _crashlytics;
  final bool enabled;

  FirebaseCrashlytics? get _instance =>
      enabled ? (_crashlytics ?? FirebaseCrashlytics.instance) : null;

  /// Active/désactive la collecte (utile pour RGPD).
  Future<void> setCollectionEnabled(bool value) async {
    final c = _instance;
    if (c == null) return;
    await c.setCrashlyticsCollectionEnabled(value);
  }

  /// Enregistre une erreur.
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) async {
    if (kDebugMode) {
      dev.log(
        '💥 ${fatal ? "FATAL" : "ERROR"} — ${reason ?? error}',
        name: 'Crashlytics',
        error: error,
        stackTrace: stack,
      );
    }
    final c = _instance;
    if (c == null) return;
    try {
      await c.recordError(error, stack, reason: reason, fatal: fatal);
    } catch (_) {}
  }

  /// Log un message (breadcrumb).
  void log(String message) {
    if (kDebugMode) {
      dev.log('📝 $message', name: 'Crashlytics');
    }
    _instance?.log(message);
  }

  /// Identifiant utilisateur.
  Future<void> setUserIdentifier(String userId) async {
    final c = _instance;
    if (c == null) return;
    await c.setUserIdentifier(userId);
  }

  /// Clé custom.
  Future<void> setCustomKey(String key, Object value) async {
    final c = _instance;
    if (c == null) return;
    await c.setCustomKey(key, value);
  }

  /// Force un crash (dev uniquement).
  void crash() {
    if (!kDebugMode) return;
    throw StateError('Test crash LUXORA');
  }

  bool get isDevOnly => !enabled && Env.current.isDev;
}
