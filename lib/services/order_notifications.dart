import 'dart:async';

/// Platform and storage boundaries keep order confirmation independent of
/// native notification availability, and allow unit tests without Firebase.
abstract class OrderNotificationPlatform {
  Future<bool> initialize(void Function() onTap);
  Future<bool> enabled();
  Future<void> requestPermission();
  Future<void> showOrder(String orderId);
}

abstract class NotificationPreferences {
  Future<bool> readFlag(String key);
  Future<void> writeFlag(String key);
}

class OrderNotifications {
  OrderNotifications(this._platform, this._preferences);
  final OrderNotificationPlatform _platform;
  final NotificationPreferences _preferences;
  final _taps = StreamController<void>.broadcast();
  Stream<void> get taps => _taps.stream;
  Future<void>? _initialization;
  bool _ready = false;
  bool _permissionHandled = false;
  final _inFlight = <String>{};

  static const permissionKey = 'orders_permission_requested_v1';
  static String orderKey(String id) => 'orders_notification_claimed_v1_$id';

  Future<void> initialize() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    try {
      _ready = await _platform.initialize(() => _taps.add(null));
    } catch (_) {
      _ready = false;
    }
  }

  /// Called from the authenticated landing screen, never from checkout.
  /// Record the attempt before prompting, including a denial or dismissal.
  Future<void> requestPermissionOnce() async {
    if (_permissionHandled) return;
    _permissionHandled = true;
    try {
      await initialize();
      if (!_ready || await _platform.enabled()) return;
      if (await _preferences.readFlag(permissionKey)) return;
      await _preferences.writeFlag(permissionKey);
      await _platform.requestPermission();
    } catch (_) {
      // Notifications are optional; storage or OS errors cannot block shopping.
    }
  }

  /// At-most-once posting attempt per confirmed order on this installation.
  /// Persist the claim before posting: a crash/uncertain OS response may lose
  /// a notification, but a receipt retry will not generate another alert.
  Future<void> notifyOrder(String orderId, {bool Function()? sessionIsCurrent}) async {
    if (orderId.isEmpty || !_inFlight.add(orderId)) return;
    try {
      await initialize();
      if (!_ready || sessionIsCurrent?.call() == false || !await _platform.enabled()) return;
      final key = orderKey(orderId);
      if (await _preferences.readFlag(key) || sessionIsCurrent?.call() == false) return;
      await _preferences.writeFlag(key);
      if (sessionIsCurrent?.call() == false) return;
      await _platform.showOrder(orderId);
    } catch (_) {
      // Do not retry an ambiguous native post or change a committed receipt.
    } finally {
      _inFlight.remove(orderId);
    }
  }
}
