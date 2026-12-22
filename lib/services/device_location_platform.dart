import '../models/device_location_fix.dart';

enum DevicePermission { granted, denied, deniedForever, unknown }
enum DeviceLocationError { denied, serviceDisabled, unsupported, timeout, failure }

/// Safe, typed platform failures without native error output or coordinates.
class DeviceLocationException implements Exception {
  const DeviceLocationException(this.kind);
  final DeviceLocationError kind;
}

/// Native boundary. The stream is used exclusively as a cancellable,
/// single-sample request; its only subscriber stops on every terminal path.
abstract class DeviceLocationPlatform {
  bool get supported;
  Future<bool> isServiceEnabled();
  Future<DevicePermission> checkPermission();
  Future<DevicePermission> requestPermission();
  Future<DevicePrecision> getPrecision();
  Stream<RawDevicePosition> positions(Duration timeout);
  Future<bool> openAppSettings();
  Future<bool> openLocationSettings();
}

/// The browser grants permission through the first bounded position request.
/// No extra request/position is needed just to prompt for permission.
abstract interface class PositionPermissionPlatform {
  bool get permissionViaPosition;
}

/// Scoped to the authenticated route's original session.
abstract class LocationSession {
  bool get isCurrent;
  Stream<bool> get changes;
}
