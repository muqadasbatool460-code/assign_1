import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/device_location_fix.dart';
import 'package:shopease/services/device_location_platform.dart';
import 'package:shopease/services/location_service.dart';
import 'device_location_fix_test.dart' show now, sample;
import 'support/fake_device_location.dart';

class FakeBrowserLocationPlatform extends FakeLocationPlatform implements PositionPermissionPlatform {
  @override
  bool get permissionViaPosition => true;
}

Future<void> waitFor(bool Function() condition) async {
  for (var i = 0; i < 50; i++) {
    if (condition()) return;
    await Future<void>.delayed(Duration.zero);
  }
  expect(condition(), isTrue, reason: 'asynchronous state did not arrive');
}

void main() {
  late FakeLocationPlatform platform;
  late FakeLocationSession session;
  LocationService? service;

  setUp(() {
    platform = FakeLocationPlatform();
    session = FakeLocationSession();
    service = null;
  });

  tearDown(() async {
    service?.dispose();
    await platform.close();
    await session.close();
  });

  LocationService start({Duration timeout = const Duration(seconds: 15)}) =>
    service = LocationService(platform: platform, session: session,
      acquisitionTimeout: timeout, now: () => now);

  test('construction and resume do not invoke platform; unsupported is safe', () async {
    platform.supported = false;
    final location = start();
    location.updateForeground(false);
    location.updateForeground(true);
    await location.acquire();
    expect(location.status, LocationStatus.unsupported);
    expect(platform.calls, isEmpty);
  });

  test('granted precise: one sample and immediate subscription cancellation', () async {
    final location = start();
    expect(location.usesBrowserPermission, isFalse);
    final pending = location.acquire();
    await waitFor(() => platform.samples.isNotEmpty);
    expect(location.status, LocationStatus.locating);
    expect(platform.lastTimeout, const Duration(seconds: 15));
    platform.latest.add(sample());
    platform.latest.add(sample(latitude: 32)); // never a tracking update
    await pending;
    expect(location.status, LocationStatus.ready);
    expect(location.fix!.coordinate.latitude, 31.123456789);
    expect(platform.cancellations, 1);
    expect(platform.calls.where((call) => call == 'request'), isEmpty);
    expect(platform.calls.where((call) => call == 'sample').length, 1);
  });

  test('browser prompts through one position request, never a second native sample', () async {
    platform = FakeBrowserLocationPlatform()..permission = DevicePermission.denied;
    final location = start();
    expect(location.usesBrowserPermission, isTrue);
    final pending = location.acquire();
    await waitFor(() => platform.samples.isNotEmpty);
    expect(platform.calls, ['service', 'check', 'sample']);
    location.updateForeground(false, mayBePermissionDialog: true);
    expect(location.status, LocationStatus.locating);
    expect(platform.cancellations, 0);
    platform.latest.add(sample(accuracy: 250));
    await pending;
    expect(location.status, LocationStatus.ready);
    expect(location.fix!.precision, DevicePrecision.unknown);
    expect(platform.cancellations, 1);
    expect(location.canOpenSettings, isFalse);
  });

  test('browser blocked permission does not obtain a position or open settings', () async {
    platform = FakeBrowserLocationPlatform()..permission = DevicePermission.deniedForever;
    final location = start();
    await location.acquire();
    expect(location.status, LocationStatus.permanentlyDenied);
    expect(platform.calls, ['service', 'check']);
    expect(location.canOpenSettings, isFalse);
  });

  test('denied then granted approximate permission; no forced precise request', () async {
    platform.permission = DevicePermission.denied;
    platform.requested = DevicePermission.granted;
    platform.precision = DevicePrecision.approximate;
    final location = start();
    final pending = location.acquire();
    await waitFor(() => platform.samples.isNotEmpty);
    platform.latest.add(sample(accuracy: 250));
    await pending;
    expect(location.status, LocationStatus.ready);
    expect(location.fix!.precision, DevicePrecision.approximate);
    expect(location.fix!.needsRefinement, isTrue);
    expect(platform.calls.where((call) => call == 'request').length, 1);
  });

  test('permission denied: no sample; settings or explicit retry available', () async {
    platform.permission = platform.requested = DevicePermission.denied;
    final location = start();
    await location.acquire();
    expect(location.status, LocationStatus.denied);
    expect(platform.samples, isEmpty);
    expect(await location.openSettings(location: false), isTrue);
    expect(platform.calls.last, 'appSettings');
    location.updateForeground(false);
    location.updateForeground(true);
    expect(platform.samples, isEmpty);
    expect(location.canAcquire, isTrue);
  });

  test('permanent denial: no repeat prompt until settings explicitly opened', () async {
    platform.permission = DevicePermission.denied;
    platform.requested = DevicePermission.deniedForever;
    final location = start();
    await location.acquire();
    expect(location.status, LocationStatus.permanentlyDenied);
    await location.acquire();
    expect(location.status, LocationStatus.permanentlyDenied);
    expect(platform.calls.where((call) => call == 'request').length, 1);
    expect(platform.samples, isEmpty);
    expect(await location.openSettings(location: false), isTrue);
    platform.permission = DevicePermission.granted;
    final pending = location.acquire();
    await waitFor(() => platform.samples.isNotEmpty);
    platform.latest.add(sample());
    await pending;
    expect(location.status, LocationStatus.ready);
  });

  test('service disabled before permission: no prompt; explicit location settings', () async {
    platform.enabled = false;
    final location = start();
    await location.acquire();
    expect(location.status, LocationStatus.serviceDisabled);
    expect(platform.calls, ['service']);
    expect(await location.openSettings(location: true), isTrue);
    expect(platform.calls.last, 'locationSettings');
    expect(platform.samples, isEmpty);
  });

  test('unknown permission is not treated as granted', () async {
    platform.permission = DevicePermission.unknown;
    final location = start();
    await location.acquire();
    expect(location.status, LocationStatus.unsupported);
    expect(platform.samples, isEmpty);
    expect(platform.calls, ['service', 'check']);
  });

  test('service switched off while permission dialog was open is rechecked', () async {
    platform.permission = DevicePermission.denied;
    platform.permissionReply = Completer<DevicePermission>();
    final location = start();
    final pending = location.acquire();
    await waitFor(() => location.status == LocationStatus.requestingPermission);
    platform.enabled = false;
    platform.permissionReply!.complete(DevicePermission.granted);
    await pending;
    expect(location.status, LocationStatus.serviceDisabled);
    expect(platform.samples, isEmpty);
  });

  test('timeout stops subscription; user can retry', () async {
    final location = start(timeout: const Duration(milliseconds: 25));
    await location.acquire();
    expect(location.status, LocationStatus.timeout);
    expect(platform.cancellations, 1);
    expect(location.fix, isNull);
    expect(location.canAcquire, isTrue);
  });

  test('native service-disabled, permission and generic errors are typed', () async {
    final location = start();
    for (final entry in {
      DeviceLocationError.serviceDisabled: LocationStatus.serviceDisabled,
      DeviceLocationError.denied: LocationStatus.denied,
      DeviceLocationError.unsupported: LocationStatus.unsupported,
      DeviceLocationError.timeout: LocationStatus.timeout,
      DeviceLocationError.failure: LocationStatus.failure,
    }.entries) {
      final count = platform.samples.length;
      final pending = location.acquire();
      await waitFor(() => platform.samples.length > count);
      platform.latest.addError(DeviceLocationException(entry.key));
      await pending;
      expect(location.status, entry.value);
      expect(location.fix, isNull);
    }
    expect(platform.cancellations, 5);
  });

  test('invalid and stale fixes do not appear in the preview', () async {
    final location = start();
    for (final raw in [sample(latitude: double.nan),
      sample(timestamp: now.subtract(const Duration(seconds: 100)))]) {
      final count = platform.samples.length;
      final pending = location.acquire();
      await waitFor(() => platform.samples.length > count);
      platform.latest.add(raw);
      await pending;
      expect(location.status, LocationStatus.invalidFix);
      expect(location.fix, isNull);
    }
  });

  test('unknown permission accuracy can be reviewed, never labelled precise', () async {
    platform.precisionError = const DeviceLocationException(DeviceLocationError.failure);
    final location = start();
    final pending = location.acquire();
    await waitFor(() => platform.samples.isNotEmpty);
    platform.latest.add(sample());
    await pending;
    expect(location.fix!.precision, DevicePrecision.unknown);
    expect(location.fix!.needsRefinement, isTrue);
  });

  test('cancel stops pending sample; stale callback and duplicate tap ignored', () async {
    final location = start();
    final pending = location.acquire();
    await waitFor(() => platform.samples.isNotEmpty);
    await location.acquire();
    expect(platform.samples.length, 1);
    final old = platform.latest;
    location.cancel();
    old.add(sample(latitude: 32));
    await pending;
    expect(location.status, LocationStatus.cancelled);
    expect(platform.cancellations, 1);
    expect(location.fix, isNull);
    final retry = location.acquire();
    await waitFor(() => platform.samples.length == 2);
    old.add(sample(latitude: 33));
    platform.latest.add(sample(latitude: 34));
    await retry;
    expect(location.fix!.coordinate.latitude, 34);
  });

  test('permission response after cancellation must not acquire location', () async {
    platform.permission = DevicePermission.denied;
    platform.permissionReply = Completer<DevicePermission>();
    final location = start();
    final pending = location.acquire();
    await waitFor(() => location.status == LocationStatus.requestingPermission);
    location.updateForeground(false, mayBePermissionDialog: true);
    expect(location.status, LocationStatus.requestingPermission);
    location.cancel();
    location.updateForeground(true);
    await location.acquire(); // old dialog still owns the native request
    platform.permissionReply!.complete(DevicePermission.granted);
    await pending;
    expect(location.status, LocationStatus.cancelled);
    expect(platform.samples, isEmpty);
    expect(platform.calls.where((call) => call == 'request').length, 1);
  });

  test('backgrounding cancels fix; resuming does not acquire again', () async {
    final location = start();
    final pending = location.acquire();
    await waitFor(() => platform.samples.isNotEmpty);
    location.updateForeground(false);
    location.updateForeground(true);
    await pending;
    expect(location.status, LocationStatus.cancelled);
    expect(platform.cancellations, 1);
    expect(platform.samples.length, 1);
    expect(location.fix, isNull);
  });

  test('session invalidation cancels in-flight sample and prevents reuse', () async {
    final location = start();
    final pending = location.acquire();
    await waitFor(() => platform.samples.isNotEmpty);
    session.end();
    platform.latest.add(sample());
    await pending;
    expect(location.status, LocationStatus.sessionEnded);
    expect(location.fix, isNull);
    expect(platform.cancellations, 1);
    session.current = true;
    await location.acquire();
    expect(platform.samples.length, 1);
  });

  test('logout during permission dialog invalidates late grant', () async {
    platform.permission = DevicePermission.denied;
    platform.permissionReply = Completer<DevicePermission>();
    final location = start();
    final pending = location.acquire();
    await waitFor(() => location.status == LocationStatus.requestingPermission);
    session.end();
    platform.permissionReply!.complete(DevicePermission.granted);
    await pending;
    expect(location.status, LocationStatus.sessionEnded);
    expect(platform.samples, isEmpty);
    expect(location.fix, isNull);
  });

  test('dispose during acquisition cancels subscription without late notifications', () async {
    final location = start();
    final pending = location.acquire();
    await waitFor(() => platform.samples.isNotEmpty);
    location.dispose();
    service = null;
    platform.latest.add(sample());
    await pending;
    expect(platform.cancellations, 1);
  });
}
