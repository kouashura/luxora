import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics_service.dart';
import '../crashlytics_service.dart';

/// FirebaseAnalytics instance.
final firebaseAnalyticsProvider = Provider<FirebaseAnalytics>((ref) {
  return FirebaseAnalytics.instance;
});

/// FirebaseCrashlytics instance.
final firebaseCrashlyticsProvider = Provider<FirebaseCrashlytics>((ref) {
  return FirebaseCrashlytics.instance;
});

/// AnalyticsService LUXORA.
final analyticsServiceProvider = Provider<AnalyticsService>((ref) {
  return AnalyticsService(
    analytics: ref.watch(firebaseAnalyticsProvider),
    enabled: !kDebugMode || true, // true partout sauf si tu veux désactiver en debug
  );
});

/// CrashlyticsService LUXORA.
final crashlyticsServiceProvider = Provider<CrashlyticsService>((ref) {
  return CrashlyticsService(
    crashlytics: ref.watch(firebaseCrashlyticsProvider),
    enabled: true,
  );
});
