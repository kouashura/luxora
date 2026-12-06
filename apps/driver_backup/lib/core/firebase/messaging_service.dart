
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';


/// Handler background.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}

  if (kDebugMode) {
    // ignore: avoid_print
    print('🔔 [BACKGROUND] ${message.messageId} — ${message.notification?.title}');
  }
}

/// Service FCM LUXORA.
class MessagingService {
  MessagingService({
    FirebaseMessaging? messaging,
    FlutterLocalNotificationsPlugin? localNotifications,
  })  : _messaging = messaging ?? FirebaseMessaging.instance,
        _local = localNotifications ?? FlutterLocalNotificationsPlugin();

  final FirebaseMessaging _messaging;
  final FlutterLocalNotificationsPlugin _local;

  void Function(RemoteMessage)? onNotificationTap;
  void Function(RemoteMessage)? onForegroundMessage;

  Future<void> initialize() async {
    if (kDebugMode) {
      // ignore: avoid_print
      print('🔔 [FCM] Initialisation...');
    }

    // ─── Permissions ──────────────────────────────────────
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    if (kDebugMode) {
      // ignore: avoid_print
      print('🔔 [FCM] Permissions : ${settings.authorizationStatus}');
    }

    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('❌ [FCM] Permissions refusées');
      }
      return;
    }

    // ─── Canal Android ────────────────────────────────────
    await _createAndroidChannel();

    // ─── Notifs locales ───────────────────────────────────
    await _initializeLocalNotifications();

    // ─── Token FCM ────────────────────────────────────────
    try {
      final token = await _messaging.getToken();
      if (kDebugMode) {
        // ignore: avoid_print
        print('═══════════════════════════════════════════════');
        // ignore: avoid_print
        print('🔑 [FCM] TOKEN : $token');
        // ignore: avoid_print
        print('═══════════════════════════════════════════════');
      }
    } catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('❌ [FCM] Erreur token : $e');
      }
    }

    // ─── Rafraîchissement ─────────────────────────────────
    _messaging.onTokenRefresh.listen((newToken) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('🔄 [FCM] Token rafraîchi : $newToken');
      }
    });

    // ─── Handlers ─────────────────────────────────────────
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);

    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleMessageOpenedApp(initialMessage);
    }

    if (kDebugMode) {
      // ignore: avoid_print
      print('✅ [FCM] Initialisation terminée');
    }
  }

  Future<String?> getToken() => _messaging.getToken();

  Future<void> subscribeToTopic(String topic) async {
    await _messaging.subscribeToTopic(topic);
  }

  Future<void> unsubscribeFromTopic(String topic) async {
    await _messaging.unsubscribeFromTopic(topic);
  }

  Future<void> _createAndroidChannel() async {
    const channel = AndroidNotificationChannel(
      'luxora_high_importance',
      'LUXORA',
      description: 'Notifications LUXORA',
      importance: Importance.high,
    );

    await _local
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }

  Future<void> _initializeLocalNotifications() async {
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _local.initialize(
      settings,
      onDidReceiveNotificationResponse: (response) {
        if (kDebugMode) {
          // ignore: avoid_print
          print('👆 [FCM] Notif tapée : ${response.payload}');
        }
      },
    );
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    if (kDebugMode) {
      // ignore: avoid_print
      print('🔔 [FCM][FOREGROUND] ${message.notification?.title}');
    }

    onForegroundMessage?.call(message);

    final notification = message.notification;
    if (notification != null) {
      await _local.show(
        notification.hashCode,
        notification.title,
        notification.body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'luxora_high_importance',
            'LUXORA',
            channelDescription: 'Notifications LUXORA',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: message.data.toString(),
      );
    }
  }

  void _handleMessageOpenedApp(RemoteMessage message) {
    if (kDebugMode) {
      // ignore: avoid_print
      print('👆 [FCM] App ouverte : ${message.data}');
    }
    onNotificationTap?.call(message);
  }
}
