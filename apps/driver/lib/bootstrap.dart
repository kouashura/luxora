import 'core/firebase/push_token_sync.dart';
import 'dart:developer' as dev;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'app/app.dart';
import 'app/splash/driver_splash.dart';
import 'core/di/injection_container.dart' as di;
import 'core/firebase/anonymous_auth_helper.dart';
import 'core/firebase/messaging_service.dart';
import 'firebase_options.dart';

const String _supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://iryohmzcgibgbeacmznq.supabase.co',
);

const String _supabaseAnonKey = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue:
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImlyeW9obXpjZ2liZ2JlYWNtem5xIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODk4NDI3MDUsImV4cCI6MjEwNTQxODcwNX0.AL4Mw7ZbgYfC5hXLxKvjfEt2O8vSGsBWiJhLgGraU2M',
);

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  WakelockPlus.enable();
  MapboxOptions.setAccessToken(const String.fromEnvironment('MAPBOX_TOKEN'));
  MapboxOptions.setAccessToken(
    const String.fromEnvironment('MAPBOX_TOKEN'),
  );

  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: DriverSplash(),
    ),
  );

  // Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Crashlytics
  FlutterError.onError = (details) {
    FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    if (kDebugMode) FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  await FirebaseCrashlytics.instance
      .setCrashlyticsCollectionEnabled(!kDebugMode);

  await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);

  // Auth anonyme
  final user = await AnonymousAuthHelper.ensureSignedIn();
  if (kDebugMode) {
    dev.log('🚀 [Driver] Firebase UID : ${user?.uid}', name: 'Bootstrap');
  }

  if (user != null) {
    await FirebaseAnalytics.instance.setUserId(id: user.uid);
    await FirebaseCrashlytics.instance.setUserIdentifier(user.uid);
  }

  // Supabase
  await sb.Supabase.initialize(
    url: _supabaseUrl,
    // ignore: deprecated_member_use
    anonKey: _supabaseAnonKey,
  );

  final supabaseAuth = sb.Supabase.instance.client.auth;
  if (supabaseAuth.currentSession == null) {
    try {
      await supabaseAuth.signInAnonymously();
    } catch (e) {
      if (kDebugMode) dev.log('⚠️ Supabase anon: $e', name: 'Bootstrap');
    }
  }

  // FCM
  FirebaseMessaging.onBackgroundMessage(
    firebaseMessagingBackgroundHandler,
  );
  await MessagingService().initialize();
  startPushTokenSync('drivers');

  // DI
  await di.init();

  await Future<void>.delayed(const Duration(milliseconds: 2000));

  runApp(const ProviderScope(child: LuxoraDriverApp()));
}
