import 'dart:async';
import 'package:shopease/models/device_location_fix.dart';
import 'package:shopease/services/device_location_platform.dart';

class FakeLocationSession implements LocationSession {
  final _changes = StreamController<bool>.broadcast(sync: true);
  bool current = true;

  @override
  bool get isCurrent => current;

  @override
  Stream<bool> get changes => _changes.stream;

  void end() {
    current = false;
    _changes.add(false);
  }

  Future<void> close() => _changes.close();
}

class FakeLocationPlatform implements DeviceLocationPlatform {
  @override
  bool supported = true;
  bool enabled = true;
  bool settingsOpened = true;
  DevicePermission permission = DevicePermission.granted;
  DevicePermission requested = DevicePermission.granted;
  DevicePrecision precision = DevicePrecision.precise;
  Completer<DevicePermission>? permissionReply;
  DeviceLocationException? precisionError;
  final calls = <String>[];
  final samples = <StreamController<RawDevicePosition>>[];
  int cancellations = 0;
  Duration? lastTimeout;

  StreamController<RawDevicePosition> get latest => samples.last;

  @override
  Future<bool> isServiceEnabled() async {
    calls.add('service');
    return enabled;
  }

  @override
  Future<DevicePermission> checkPermission() async {
    calls.add('check');
    return permission;
  }

  @override
  Future<DevicePermission> requestPermission() async {
    calls.add('request');
    permission = permissionReply == null ? requested : await permissionReply!.future;
    return permission;
  }

  @override
  Future<DevicePrecision> getPrecision() async {
    calls.add('precision');
    if (precisionError != null) throw precisionError!;
    return precision;
  }

  @override
  Stream<RawDevicePosition> positions(Duration timeout) {
    calls.add('sample');
    lastTimeout = timeout;
    final controller = StreamController<RawDevicePosition>(
      onCancel: () { cancellations++; });
    samples.add(controller);
    return controller.stream;
  }

  @override
  Future<bool> openAppSettings() async {
    calls.add('appSettings');
    return settingsOpened;
  }

  @override
  Future<bool> openLocationSettings() async {
    calls.add('locationSettings');
    return settingsOpened;
  }

  Future<void> close() async {
    for (final sample in samples) {
      if (!sample.isClosed) await sample.close();
    }
  }
}
