import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Enregistre le jeton de notification dans la fiche de l'utilisateur connecté
/// (`users/{uid}` ou `drivers/{uid}`), que le serveur utilise pour l'alerter.
void startPushTokenSync(String collection) {
  Future<void> channel() async {
    try {
      await FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(const AndroidNotificationChannel(
            'luxora_high_importance',
            'Luxora',
            importance: Importance.high,
          ));
    } catch (_) {}
  }

  Future<bool> save(String? token) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || token == null || token.isEmpty) return false;
    final ref = FirebaseFirestore.instance.collection(collection).doc(uid);
    final data = {
      'fcmToken': token,
      'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
    };
    try {
      if (collection == 'drivers') {
        await ref.update(data); // la fiche chauffeur existe après l'inscription
      } else {
        await ref.set(data, SetOptions(merge: true));
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> sync() async {
    await channel();
    for (final wait in const [0, 15, 45, 120, 300]) {
      if (wait > 0) await Future<void>.delayed(Duration(seconds: wait));
      final token = await FirebaseMessaging.instance.getToken();
      if (await save(token)) return;
    }
  }

  FirebaseAuth.instance.authStateChanges().listen((u) {
    if (u != null) unawaited(sync());
  });
  FirebaseMessaging.instance.onTokenRefresh.listen((t) => save(t));
}
