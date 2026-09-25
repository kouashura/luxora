import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Service de notifications locales (sans serveur).
///
/// Utilisé pour prévenir le client à chaque changement de statut de sa course.
class LocalNotificationService {
  LocalNotificationService._();
  static final LocalNotificationService instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  /// Canal Android (importance MAX pour que la notif s'affiche bien)
  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'luxora_ride_status',
    'Statut de course',
    description: 'Notifications de suivi de votre course LUXORA',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  /// Initialise le service (à appeler une fois dans bootstrap)
  Future<void> initialize({
    void Function(NotificationResponse)? onTap,
  }) async {
    if (_initialized) return;

    // ─── Android ─────────────────────────────
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    // ─── iOS ─────────────────────────────────
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: onTap,
    );

    // Crée le canal Android
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_channel);

    // Demande les permissions Android 13+
    await androidPlugin?.requestNotificationsPermission();

    // Demande les permissions iOS
    final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    await iosPlugin?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );

    _initialized = true;
    if (kDebugMode) {
      debugPrint('✅ LocalNotificationService initialisé');
    }
  }

  /// Affiche une notification silencieuse (sans son).
  Future<void> showSilent({
    required String title,
    required String body,
    int id = 0,
  }) async {
    await _show(
      id: id,
      title: title,
      body: body,
      importance: Importance.defaultImportance,
      playSound: false,
    );
  }

  /// Affiche une notification avec son système.
  Future<void> showWithSound({
    required String title,
    required String body,
    int id = 0,
  }) async {
    await _show(
      id: id,
      title: title,
      body: body,
      importance: Importance.max,
      playSound: true,
    );
  }

  Future<void> _show({
    required int id,
    required String title,
    required String body,
    required Importance importance,
    required bool playSound,
  }) async {
    if (!_initialized) {
      if (kDebugMode) {
        debugPrint('⚠️ LocalNotificationService non initialisé');
      }
      return;
    }

    final androidDetails = AndroidNotificationDetails(
      _channel.id,
      _channel.name,
      channelDescription: _channel.description,
      importance: importance,
      priority: importance == Importance.max
          ? Priority.high
          : Priority.defaultPriority,
      playSound: playSound,
      enableVibration: true,
      icon: '@mipmap/ic_launcher',
    );

    final iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: playSound,
    );

    await _plugin.show(
      id,
      title,
      body,
      NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      ),
    );
  }

  /// Annule toutes les notifications.
  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }
}
