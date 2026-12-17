import 'core/firebase/push_token_sync.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'dart:async';
import 'dart:developer' as dev;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'app/app.dart';
import 'app/splash/luxora_splash_screen.dart';
import 'core/di/injection_container.dart' as di;
import 'core/firebase/anonymous_auth_helper.dart';
import 'core/firebase/messaging_service.dart';
import 'core/services/local_notification_service.dart';
import 'firebase_options.dart';

final String _supabaseUrl = dotenv.env['SUPABASE_URL'] ?? '';

final String _supabaseAnonKey = dotenv.env['SUPABASE_ANON_KEY'] ?? '';

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  WakelockPlus.enable();
  MapboxOptions.setAccessToken(const String.fromEnvironment('MAPBOX_TOKEN'));

  // ─── Chargement .env ────────────────────────────────
  await dotenv.load(fileName: '.env');

  // ─── Splash immédiat ─────────────────────────────────────
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: LuxoraSplashScreen(),
    ),
  );

  // ─── Firebase ────────────────────────────────────────────
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // ─── Crashlytics : capture globale ───────────────────────
  FlutterError.onError = (details) {
    FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    if (kDebugMode) {
      FlutterError.presentError(details);
    }
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  // ─── Crashlytics : désactive en debug ────────────────────
  await FirebaseCrashlytics.instance
      .setCrashlyticsCollectionEnabled(!kDebugMode);

  // Active la collecte Analytics (obligatoire en debug pour DebugView)
  await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);

  // ─── Firebase Auth anonyme ───────────────────────────────
  if (kDebugMode) {
    dev.log('🚀 [Bootstrap] Firebase Auth anonyme...', name: 'Bootstrap');
  }
  final user = await AnonymousAuthHelper.ensureSignedIn();
  if (kDebugMode) {
    dev.log('🚀 [Bootstrap] Firebase UID : ${user?.uid}', name: 'Bootstrap');
  }

  // ─── Analytics + Crashlytics : user id ───────────────────
  if (user != null) {
    await FirebaseAnalytics.instance.setUserId(id: user.uid);
    await FirebaseCrashlytics.instance.setUserIdentifier(user.uid);
  }

  // ─── Supabase (Storage KYC) ──────────────────────────────
  if (kDebugMode) {
    dev.log('🚀 [Bootstrap] Initialisation Supabase...', name: 'Bootstrap');
  }
  await sb.Supabase.initialize(
    url: _supabaseUrl,
    // ignore: deprecated_member_use
    anonKey: _supabaseAnonKey,
  );

  // Sign-in anonyme Supabase (pour RLS Storage)
  final supabaseAuth = sb.Supabase.instance.client.auth;
  if (supabaseAuth.currentSession == null) {
    try {
      await supabaseAuth.signInAnonymously();
      if (kDebugMode) {
        dev.log(
          '🚀 [Bootstrap] Supabase UID : ${supabaseAuth.currentUser?.id}',
          name: 'Bootstrap',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        dev.log(
          '⚠️ [Bootstrap] Supabase anon auth échoué : $e',
          name: 'Bootstrap',
        );
      }
    }
  }

  // ─── FCM background handler ──────────────────────────────
  FirebaseMessaging.onBackgroundMessage(
    firebaseMessagingBackgroundHandler,
  );

  // ─── FCM ─────────────────────────────────────────────────
  final messagingService = MessagingService();
  await messagingService.initialize();
  startPushTokenSync('users');

  // ─── Notifications locales ───────────────────────────────
  await LocalNotificationService.instance.initialize();

  // ─── DI ──────────────────────────────────────────────────
  await di.init();

  // ─── Splash delay ────────────────────────────────────────
  await Future<void>.delayed(const Duration(milliseconds: 2400));

  // ─── App réelle ──────────────────────────────────────────
  runApp(
    const ProviderScope(
      child: LuxoraApp(),
    ),
  );
}
