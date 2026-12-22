import 'delivery_location.dart';

/// Permission precision is distinct from measured horizontal accuracy.
enum DevicePrecision { precise, approximate, unknown }

/// A transient sample from the platform boundary; no native plugin types.
/// Invalid data is rejected before becoming a DeviceLocationFix.
class RawDevicePosition {
  const RawDevicePosition({required this.latitude, required this.longitude,
    required this.timestamp, this.accuracyMeters});
  final double latitude;
  final double longitude;
  final DateTime timestamp;
  final double? accuracyMeters;
}

/// Validated device fix, not a confirmed delivery pin or an address.
/// Timestamp is used only to check freshness; no persistence is implemented.
class DeviceLocationFix {
  const DeviceLocationFix._(this.coordinate, this.timestamp,
    this.accuracyMeters, this.precision);

  static const maxSampleAge = Duration(seconds: 60);
  static const maxFutureSkew = Duration(seconds: 5);
  static const poorAccuracyMeters = 100.0;
  static const maxAccuracyMeters = 20100000.0;

  final DeliveryCoordinate coordinate;
  final DateTime timestamp;
  final double? accuracyMeters;
  final DevicePrecision precision;

  bool get needsRefinement => precision != DevicePrecision.precise ||
      accuracyMeters == null || accuracyMeters! > poorAccuracyMeters ||
      !coordinate.displayable;

  bool isFresh(DateTime now) {
    final age = now.difference(timestamp);
    return age <= maxSampleAge && age >= -maxFutureSkew;
  }

  static DeviceLocationFix? tryCreate(RawDevicePosition raw, {
    required DevicePrecision precision, required DateTime now,
  }) {
    final coordinate = DeliveryCoordinate.tryCreate(raw.latitude, raw.longitude);
    if (coordinate == null) return null;
    final accuracy = raw.accuracyMeters;
    // Missing/unusable horizontal accuracy is unknown, never invented or
    // transformed into a zero-error estimate.
    final estimate = accuracy != null && accuracy.isFinite &&
        accuracy > 0 && accuracy <= maxAccuracyMeters ? accuracy : null;
    final fix = DeviceLocationFix._(coordinate, raw.timestamp, estimate, precision);
    return fix.isFresh(now) ? fix : null;
  }
}
