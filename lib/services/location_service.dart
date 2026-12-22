import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/device_location_fix.dart';
import 'device_location_platform.dart';

enum LocationStatus {
  idle, checking, requestingPermission, locating, ready, denied, permanentlyDenied,
  serviceDisabled, timeout, invalidFix, unsupported, failure, cancelled, sessionEnded,
}

/// Route-owned coordinator. Its constructor does not check permissions, prompt,
/// or start native location work. Only acquire() starts a user-requested fix.
class LocationService extends ChangeNotifier {
  LocationService({required this.platform, required this.session,
    this.acquisitionTimeout = const Duration(seconds: 15),
    this.platformTimeout = const Duration(seconds: 5),
    DateTime Function()? now}) : _now = now ?? DateTime.now {
    _status = !session.isCurrent ? LocationStatus.sessionEnded
        : platform.supported ? LocationStatus.idle : LocationStatus.unsupported;
    _ended = !session.isCurrent;
    _sessionSubscription = session.changes.listen((current) {
      if (!current) _endSession();
    }, onError: (Object _) => _endSession());
  }

  final DeviceLocationPlatform platform;
  final LocationSession session;
  final Duration acquisitionTimeout;
  final Duration platformTimeout;
  final DateTime Function() _now;

  late LocationStatus _status;
  DeviceLocationFix? _fix;
  late final StreamSubscription<bool> _sessionSubscription;
  StreamSubscription<RawDevicePosition>? _positionSubscription;
  Future<void>? _stopping;
  Completer<RawDevicePosition>? _pendingSample;
  Timer? _deadline;
  bool _running = false;
  bool _openingSettings = false;
  bool _disposed = false;
  bool _ended = false;
  bool _foreground = true;
  bool _blockedHint = false;
  bool _cleanupFailed = false;
  int _generation = 0;

  LocationStatus get status => _status;
  DeviceLocationFix? get fix => !_ended && session.isCurrent ? _fix : null;
  bool get busy => _running || _openingSettings;
  bool get sessionActive => !_disposed && !_ended && session.isCurrent;
  bool get requiresRestart => _cleanupFailed;
  bool get canAcquire => !_disposed && !_ended && session.isCurrent &&
      _foreground && platform.supported && !busy && !_cleanupFailed;
  bool get usesBrowserPermission {
    final device = platform;
    // These are independent interfaces, so Dart does not promote the
    // DeviceLocationPlatform reference to PositionPermissionPlatform.
    return device is PositionPermissionPlatform &&
        (device as PositionPermissionPlatform).permissionViaPosition;
  }
  bool get canOpenSettings => !usesBrowserPermission && !_disposed && !_ended && session.isCurrent &&
      _foreground && platform.supported && !busy;

  void _publish(LocationStatus status, [DeviceLocationFix? fix]) {
    if (_disposed) return;
    _status = status;
    _fix = fix;
    notifyListeners();
  }

  bool _active(int generation) {
    if (_disposed || _ended || generation != _generation) return false;
    if (!session.isCurrent) {
      _endSession();
      return false;
    }
    if (!_foreground) {
      cancel();
      return false;
    }
    return true;
  }

  /// A permission dialog may make Android's activity inactive. Let that
  /// dialog resolve, but never acquire a sample while away from the app.
  /// Returning from settings does not start a location request.
  void updateForeground(bool foreground, {bool mayBePermissionDialog = false}) {
    if (_disposed || _ended) return;
    // Web inactive can be the browser's permission bubble on a still-visible
    // tab. Allow only the already requested single sample in that case.
    // Hidden/paused states pass mayBePermissionDialog=false and cancel.
    if (usesBrowserPermission && _foreground && !foreground && mayBePermissionDialog &&
        _running && _status == LocationStatus.locating) {
      return;
    }
    if (_foreground == foreground &&
        (foreground || mayBePermissionDialog)) {
      return;
    }
    _foreground = foreground;
    if (!foreground && (_running || _fix != null) &&
        !(mayBePermissionDialog && (_status == LocationStatus.requestingPermission ||
          (usesBrowserPermission && _status == LocationStatus.locating)))) {
      cancel();
    } else {
      notifyListeners();
    }
  }

  void _endSession() {
    if (_disposed || _ended) return;
    _ended = true;
    _invalidate();
    _publish(LocationStatus.sessionEnded);
  }

  void _invalidate() {
    _generation++;
    final pending = _pendingSample;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(const _Cancelled());
    }
    // Start cancellation immediately, even if a native sample has not arrived.
    unawaited(_stopPosition());
  }

  void cancel() {
    if (_disposed || _ended) return;
    _invalidate();
    _publish(LocationStatus.cancelled);
  }

  void clear() {
    if (_disposed || _ended) return;
    _invalidate();
    _publish(LocationStatus.idle);
  }

  Future<void> acquire() async {
    if (_disposed || _ended) return;
    if (!session.isCurrent) {
      _endSession();
      return;
    }
    if (!canAcquire) return;
    final generation = ++_generation;
    _running = true;
    _publish(LocationStatus.checking);
    try {
      if (!_active(generation)) return;
      final enabled = await platform.isServiceEnabled().timeout(platformTimeout);
      if (!_active(generation)) return;
      if (!enabled) {
        _publish(LocationStatus.serviceDisabled);
        return;
      }
      var permission = await platform.checkPermission().timeout(platformTimeout);
      if (!_active(generation)) return;
      // Chrome prompts directly during watchPosition. Avoid a second sample
      // via requestPermission and never label browser precision as precise.
      if (usesBrowserPermission) {
        if (permission == DevicePermission.deniedForever) {
          _publish(LocationStatus.permanentlyDenied);
          return;
        }
        _publish(LocationStatus.locating);
        if (!_active(generation)) return;
        final raw = await _readSinglePosition();
        if (!_active(generation)) return;
        if (_cleanupFailed) {
          _publish(LocationStatus.failure);
          return;
        }
        final validated = DeviceLocationFix.tryCreate(raw,
          precision: DevicePrecision.unknown, now: _now());
        _publish(validated == null ? LocationStatus.invalidFix : LocationStatus.ready, validated);
        return;
      }
      if (permission == DevicePermission.denied && !_blockedHint) {
        _publish(LocationStatus.requestingPermission);
        if (!_active(generation)) return;
        // The OS owns the duration and dismissal of its permission dialog.
        // Keep the operation locked until it answers; cancellation invalidates
        // the response rather than allowing an overlapping native prompt.
        permission = await platform.requestPermission();
        if (permission == DevicePermission.deniedForever &&
            !_disposed && !_ended && session.isCurrent) {
          _blockedHint = true;
        }
        if (!_active(generation)) return;
      }
      if (permission == DevicePermission.deniedForever ||
          (permission == DevicePermission.denied && _blockedHint)) {
        _blockedHint = true;
        _publish(LocationStatus.permanentlyDenied);
        return;
      }
      if (permission == DevicePermission.denied) {
        _publish(LocationStatus.denied);
        return;
      }
      if (permission != DevicePermission.granted) {
        _publish(LocationStatus.unsupported);
        return;
      }
      _blockedHint = false;
      var precision = DevicePrecision.unknown;
      try {
        precision = await platform.getPrecision().timeout(platformTimeout);
      } on DeviceLocationException catch (error) {
        if (error.kind == DeviceLocationError.denied ||
            error.kind == DeviceLocationError.serviceDisabled ||
            error.kind == DeviceLocationError.unsupported) {
          rethrow;
        }
        // Permission is granted but precise/approximate classification failed.
        // The fix can be reviewed as unknown precision instead.
      } on TimeoutException {
        // Same fallback; no fabricated precision.
      }
      if (!_active(generation)) return;
      // The service can be switched off while the permission dialog is open.
      final stillEnabled = await platform.isServiceEnabled().timeout(platformTimeout);
      if (!_active(generation)) return;
      if (!stillEnabled) {
        _publish(LocationStatus.serviceDisabled);
        return;
      }
      // A native permission can be revoked while precision/service checks
      // are in flight. Recheck without triggering a second permission dialog.
      final permissionNow = await platform.checkPermission().timeout(platformTimeout);
      if (!_active(generation)) return;
      if (permissionNow != DevicePermission.granted) {
        _publish(switch (permissionNow) {
          DevicePermission.denied => LocationStatus.denied,
          DevicePermission.deniedForever => LocationStatus.permanentlyDenied,
          _ => LocationStatus.unsupported,
        });
        return;
      }
      _publish(LocationStatus.locating);
      if (!_active(generation)) return;
      final raw = await _readSinglePosition();
      if (!_active(generation)) return;
      if (_cleanupFailed) {
        _publish(LocationStatus.failure);
        return;
      }
      final validated = DeviceLocationFix.tryCreate(raw, precision: precision, now: _now());
      _publish(validated == null ? LocationStatus.invalidFix : LocationStatus.ready, validated);
    } on _Cancelled {
      // A cancelled generation must never publish a late fix.
    } on TimeoutException {
      if (_active(generation)) _publish(LocationStatus.timeout);
    } on DeviceLocationException catch (error) {
      if (_active(generation)) {
        _publish(switch (error.kind) {
          DeviceLocationError.denied => LocationStatus.denied,
          DeviceLocationError.serviceDisabled => LocationStatus.serviceDisabled,
          DeviceLocationError.unsupported => LocationStatus.unsupported,
          DeviceLocationError.timeout => LocationStatus.timeout,
          DeviceLocationError.failure => LocationStatus.failure,
        });
      }
    } catch (_) {
      if (_active(generation)) _publish(LocationStatus.failure);
    } finally {
      _running = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<RawDevicePosition> _readSinglePosition() async {
    final result = Completer<RawDevicePosition>();
    _pendingSample = result;
    _stopping = null;
    _deadline = Timer(acquisitionTimeout, () {
      if (!result.isCompleted) result.completeError(TimeoutException('Location timeout'));
    });
    try {
      _positionSubscription = platform.positions(acquisitionTimeout).listen(
        (sample) {
          if (!result.isCompleted) result.complete(sample);
        },
        onError: (Object error, StackTrace stack) {
          if (!result.isCompleted) result.completeError(error, stack);
        },
        onDone: () {
          if (!result.isCompleted) {
            result.completeError(const DeviceLocationException(DeviceLocationError.failure));
          }
        },
      );
      return await result.future;
    } finally {
      _pendingSample = null;
      await _stopPosition();
    }
  }

  Future<void> _stopPosition() {
    _deadline?.cancel();
    _deadline = null;
    final subscription = _positionSubscription;
    _positionSubscription = null;
    if (subscription != null) _stopping = _cancelSubscription(subscription);
    return _stopping ?? Future<void>.value();
  }

  Future<void> _cancelSubscription(StreamSubscription<RawDevicePosition> subscription) async {
    try {
      await subscription.cancel().timeout(platformTimeout);
    } catch (_) {
      // Fail closed for this route if we cannot confirm native teardown.
      // The native subscription also has its own bounded time limit.
      _cleanupFailed = true;
    }
  }

  Future<bool> openSettings({required bool location}) async {
    if (!canOpenSettings) return false;
    _openingSettings = true;
    notifyListeners();
    try {
      final opened = await (location ? platform.openLocationSettings()
          : platform.openAppSettings()).timeout(platformTimeout);
      if (_disposed || _ended || !session.isCurrent) return false;
      if (opened && !location) _blockedHint = false;
      return opened;
    } catch (_) {
      return false;
    } finally {
      _openingSettings = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _fix = null;
    _invalidate();
    unawaited(_sessionSubscription.cancel().catchError((Object _) {}));
    super.dispose();
  }
}

class _Cancelled implements Exception {
  const _Cancelled();
}
