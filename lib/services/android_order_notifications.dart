import 'dart:ui' show Color;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'order_notifications.dart';

class DeviceNotificationPreferences implements NotificationPreferences {
  final _preferences = SharedPreferencesAsync();

  @override
  Future<bool> readFlag(String key) async => await _preferences.getBool(key) ?? false;

  @override
  Future<void> writeFlag(String key) => _preferences.setBool(key, true);
}

class AndroidOrderNotificationPlatform implements OrderNotificationPlatform {
  final _plugin = FlutterLocalNotificationsPlugin();
  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  static const channelId = 'orders';
  static const channelName = 'Orders';
  static const channelDescription = 'Updates about your orders';
  static const openPayload = 'open_home';

  @override
  Future<bool> initialize(void Function() onTap) async {
    // This project has an Android target. Unsupported platforms remain usable.
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    final initialized = await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_order_notification')),
      onDidReceiveNotificationResponse: (response) {
        if (response.payload == openPayload) onTap();
      },
    );
    if (initialized != true || _android == null) return false;
    await _android!.createNotificationChannel(const AndroidNotificationChannel(
      channelId, channelName, description: channelDescription,
      importance: Importance.defaultImportance,
    ));
    // On cold launch the native tap opens MainActivity; normal Splash/Login
    // routing restores the authenticated Home without bypassing authentication.
    return true;
  }

  @override
  Future<bool> enabled() async => await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<void> requestPermission() async {
    // The plugin requests POST_NOTIFICATIONS on Android 13+ only.
    await _android?.requestNotificationsPermission();
  }

  // Stable positive Android integer ID. The order-specific Android tag also
  // distinguishes notifications in the unlikely event of an integer collision.
  static int notificationId(String orderId) {
    var hash = 0;
    for (final unit in orderId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash;
  }

  @override
  Future<void> showOrder(String orderId) => _plugin.show(
    id: notificationId(orderId),
    title: 'Order placed',
    body: 'Order $orderId: delivery in 3–5 days.',
    notificationDetails: NotificationDetails(android: AndroidNotificationDetails(
      channelId, channelName, channelDescription: channelDescription,
      icon: 'ic_order_notification', importance: Importance.defaultImportance,
      priority: Priority.defaultPriority, autoCancel: true, onlyAlertOnce: true,
      visibility: NotificationVisibility.private, tag: orderId,
      color: const Color(0xFF172A5A),
    )),
    payload: openPayload,
  );
}

final orderNotifications = OrderNotifications(
  AndroidOrderNotificationPlatform(), DeviceNotificationPreferences(),
);
