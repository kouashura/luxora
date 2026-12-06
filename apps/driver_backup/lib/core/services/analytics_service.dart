import 'dart:developer' as dev;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

import '../config/env.dart';

/// Service d'analytics LUXORA — wrapper Firebase Analytics.
class AnalyticsService {
  AnalyticsService({
    FirebaseAnalytics? analytics,
    this.enabled = true,
  }) : _analytics = analytics;

  final FirebaseAnalytics? _analytics;
  final bool enabled;

  FirebaseAnalytics? get _instance =>
      enabled ? (_analytics ?? FirebaseAnalytics.instance) : null;

  /// Observer pour Navigator (log automatique des écrans).
  FirebaseAnalyticsObserver? get observer {
    final a = _instance;
    return a == null ? null : FirebaseAnalyticsObserver(analytics: a);
  }

  // ─── Base ──────────────────────────────────────────────
  Future<void> logEvent(
    String name, [
    Map<String, Object>? parameters,
  ]) async {
    if (kDebugMode) {
      dev.log(
        '📊 $name${parameters != null ? " — $parameters" : ""}',
        name: 'Analytics',
      );
    }
    final a = _instance;
    if (a == null) return;
    try {
      await a.logEvent(name: name, parameters: parameters);
    } catch (e) {
      if (kDebugMode) dev.log('⚠️ Analytics error: $e');
    }
  }

  Future<void> logScreen(String screenName) async {
    final a = _instance;
    if (a == null) return;
    try {
      await a.logScreenView(screenName: screenName);
    } catch (_) {}
  }

  Future<void> setUserId(String? uid) async {
    final a = _instance;
    if (a == null) return;
    try {
      await a.setUserId(id: uid);
    } catch (_) {}
  }

  Future<void> setUserProperty({
    required String name,
    required String value,
  }) async {
    final a = _instance;
    if (a == null) return;
    try {
      await a.setUserProperty(name: name, value: value);
    } catch (_) {}
  }

  // ─── Événements LUXORA ─────────────────────────────────
  Future<void> logLogin({required String method}) =>
      logEvent('login', {'method': method});

  Future<void> logSignUp({required String method}) =>
      logEvent('sign_up', {'method': method});

  Future<void> logKycSubmitted() => logEvent('kyc_submitted');

  Future<void> logKycApproved() => logEvent('kyc_approved');

  Future<void> logBookingCreated({
    required String vehicleId,
    required double price,
  }) =>
      logEvent('booking_created', {
        'vehicle_id': vehicleId,
        'price': price,
      });

  Future<void> logBookingCancelled(String bookingId) =>
      logEvent('booking_cancelled', {'booking_id': bookingId});

  Future<void> logPaymentCompleted({
    required double amount,
    required String currency,
  }) =>
      logEvent('payment_completed', {
        'amount': amount,
        'currency': currency,
      });

  Future<void> logPaymentFailed({
    required double amount,
    required String currency,
    required String reason,
  }) =>
      logEvent('payment_failed', {
        'amount': amount,
        'currency': currency,
        'reason': reason,
      });

  Future<void> logConciergeMessageSent() =>
      logEvent('concierge_message_sent');

  Future<void> logSosTriggered() => logEvent('sos_triggered');

  Future<void> logLanguageChanged(String locale) =>
      logEvent('language_changed', {'locale': locale});

  Future<void> logFavoriteAdded(String driverId) =>
      logEvent('favorite_added', {'driver_id': driverId});

  Future<void> logFavoriteRemoved(String driverId) =>
      logEvent('favorite_removed', {'driver_id': driverId});

  bool get isDevOnly => !enabled && Env.current.isDev;
}
