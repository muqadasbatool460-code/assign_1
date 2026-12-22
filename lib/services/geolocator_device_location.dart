import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import '../models/device_location_fix.dart';
import 'device_location_platform.dart';

/// Android and browser adapter for foreground, user-requested location.
/// No background mode, foreground notification, cached last-known position,
/// continuous listener or GPS use during construction.
class GeolocatorDeviceLocation implements DeviceLocationPlatform, PositionPermissionPlatform {
  const GeolocatorDeviceLocation();

  // The plugin is process-scoped. A newly opened route must not overlap
  // a permission dialog or subscription still being torn down by an old one.
  static bool _promptInUse = false;
  static bool _sampleInUse = false;

  @override
  bool get supported => kIsWeb || defaultTargetPlatform == TargetPlatform.android;

  @override
  bool get permissionViaPosition => kIsWeb;

  DeviceLocationException _translate(Object error) {
    if (error is TimeoutException) {
      return const DeviceLocationException(DeviceLocationError.timeout);
    }
    if (error is LocationServiceDisabledException) {
      return const DeviceLocationException(DeviceLocationError.serviceDisabled);
    }
    if (error is PermissionDeniedException ||
        (error is PlatformException && error.code == 'PERMISSION_DENIED')) {
      return const DeviceLocationException(DeviceLocationError.denied);
    }
    if (error is MissingPluginException || error is UnsupportedError ||
        error is UnimplementedError || error is PermissionDefinitionsNotFoundException) {
      return const DeviceLocationException(DeviceLocationError.unsupported);
    }
    return const DeviceLocationException(DeviceLocationError.failure);
  }

  Future<T> _call<T>(Future<T> Function() action) async {
    if (!supported) {
      throw const DeviceLocationException(DeviceLocationError.unsupported);
    }
    try {
      return await action();
    } catch (error) {
      throw _translate(error);
    }
  }

  DevicePermission _permission(LocationPermission permission) => switch (permission) {
    LocationPermission.whileInUse || LocationPermission.always => DevicePermission.granted,
    LocationPermission.denied => DevicePermission.denied,
    LocationPermission.deniedForever => DevicePermission.deniedForever,
    LocationPermission.unableToDetermine => DevicePermission.unknown,
  };

  @override
  Future<bool> isServiceEnabled() => _call(Geolocator.isLocationServiceEnabled);

  @override
  Future<DevicePermission> checkPermission() =>
      _call(() async => _permission(await Geolocator.checkPermission()));

  @override
  Future<DevicePermission> requestPermission() async {
    if (kIsWeb) return DevicePermission.unknown; // Browser prompts on the position stream.
    if (_promptInUse) {
      throw const DeviceLocationException(DeviceLocationError.failure);
    }
    _promptInUse = true;
    try {
      return await _call(() async => _permission(await Geolocator.requestPermission()));
    } finally {
      _promptInUse = false;
    }
  }

  @override
  Future<DevicePrecision> getPrecision() => _call(() async {
    if (kIsWeb) return DevicePrecision.unknown;
    final accuracy = await Geolocator.getLocationAccuracy();
    return accuracy == LocationAccuracyStatus.precise
        ? DevicePrecision.precise
        : DevicePrecision.approximate;
  });

  @override
  Stream<RawDevicePosition> positions(Duration timeout) async* {
    if (!supported) {
      throw const DeviceLocationException(DeviceLocationError.unsupported);
    }
    if (_sampleInUse) {
      throw const DeviceLocationException(DeviceLocationError.failure);
    }
    _sampleInUse = true;
    try {
      // A bounded subscription allows actual native cancellation on leave.
      // Unlike a persistent location stream, only one sample is consumed.
      yield* Geolocator.getPositionStream(locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: timeout,
      )).map((position) => RawDevicePosition(
        latitude: position.latitude,
        longitude: position.longitude,
        timestamp: position.timestamp,
        accuracyMeters: position.accuracy,
      )).transform(StreamTransformer<RawDevicePosition, RawDevicePosition>.fromHandlers(
        handleError: (error, stack, sink) => sink.addError(_translate(error)),
      ));
    } catch (error) {
      throw _translate(error);
    } finally {
      // yield* forwards subscriber cancellation to the native stream.
      _sampleInUse = false;
    }
  }

  @override
  Future<bool> openAppSettings() => kIsWeb ? Future.value(false) : _call(Geolocator.openAppSettings);

  @override
  Future<bool> openLocationSettings() => kIsWeb ? Future.value(false) : _call(Geolocator.openLocationSettings);
}
