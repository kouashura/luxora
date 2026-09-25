// LUXORA Driver — Firebase config (Android + iOS + Web)

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return android;
    }
  }

  // ─── Android ────────────────────────────────────────
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAsErrZ-6pud210HA4Nwj-hdb6ZNEZpy4E',
    appId: '1:338687070096:android:99c445192a48aaa3bf6d15',
    messagingSenderId: '338687070096',
    projectId: 'luxora-2d672',
    storageBucket: 'luxora-2d672.firebasestorage.app',
  );

  // ─── iOS ────────────────────────────────────────────
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDjt54hp4sFHlAkxE7dUP6uUg-V6c9IDTU',
    appId: '1:338687070096:ios:a8b7c6c792d3aac7bf6d15',
    messagingSenderId: '338687070096',
    projectId: 'luxora-2d672',
    storageBucket: 'luxora-2d672.firebasestorage.app',
    iosBundleId: 'com.luxora.driver',
  );

  // ─── Web ────────────────────────────────────────────
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBGX3I5jbfznHuMRwP4oEwqcBAZ0HZiaL0',
    appId: '1:338687070096:web:b4c96b25394152c4bf6d15',
    messagingSenderId: '338687070096',
    projectId: 'luxora-2d672',
    authDomain: 'luxora-2d672.firebaseapp.com',
    storageBucket: 'luxora-2d672.firebasestorage.app',
    measurementId: 'G-0MBGZBLFYS',
  );
}
