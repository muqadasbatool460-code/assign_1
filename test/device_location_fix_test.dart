import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/device_location_fix.dart';

final now = DateTime.utc(2026, 12, 21, 10);
RawDevicePosition sample({double latitude = 31.123456789, double longitude = 73.87654321,
    double? accuracy = 10, DateTime? timestamp}) => RawDevicePosition(
  latitude: latitude, longitude: longitude, accuracyMeters: accuracy,
  timestamp: timestamp ?? now);

DeviceLocationFix? parse(RawDevicePosition raw, {
  DevicePrecision precision = DevicePrecision.precise,
}) => DeviceLocationFix.tryCreate(raw, precision: precision, now: now);

void main() {
  test('retains exact coordinates; precision and measured accuracy are distinct', () {
    final fix = parse(sample())!;
    expect(fix.coordinate.latitude, 31.123456789);
    expect(fix.coordinate.longitude, 73.87654321);
    expect(fix.accuracyMeters, 10);
    expect(fix.needsRefinement, isFalse);
    expect(parse(sample(), precision: DevicePrecision.approximate)!.needsRefinement, isTrue);
    expect(parse(sample(), precision: DevicePrecision.unknown)!.needsRefinement, isTrue);
  });

  test('rejects nonfinite and out of bounds coordinates', () {
    for (final bad in [double.nan, double.infinity, -90.01, 90.01]) {
      expect(parse(sample(latitude: bad)), isNull);
    }
    for (final bad in [double.nan, double.negativeInfinity, -180.01, 180.01]) {
      expect(parse(sample(longitude: bad)), isNull);
    }
    expect(parse(sample(latitude: 90, longitude: 180))!.needsRefinement, isTrue);
    expect(parse(sample(latitude: 0, longitude: 0)), isNotNull);
  });

  test('validates time: inclusive 60-second age and 5-second clock skew', () {
    expect(parse(sample(timestamp: now.subtract(const Duration(seconds: 60)))), isNotNull);
    expect(parse(sample(timestamp: now.subtract(const Duration(seconds: 61)))), isNull);
    expect(parse(sample(timestamp: now.add(const Duration(seconds: 5)))), isNotNull);
    expect(parse(sample(timestamp: now.add(const Duration(seconds: 6)))), isNull);
    expect(parse(sample())!.isFresh(now.add(const Duration(seconds: 61))), isFalse);
  });

  test('poor and unknown accuracy never become a false precise estimate', () {
    expect(parse(sample(accuracy: 100))!.needsRefinement, isFalse);
    expect(parse(sample(accuracy: 100.1))!.needsRefinement, isTrue);
    for (final bad in <double?>[null, 0, -1, double.nan, double.infinity, 20100001]) {
      final value = parse(sample(accuracy: bad))!;
      expect(value.accuracyMeters, isNull);
      expect(value.needsRefinement, isTrue);
    }
    expect(parse(sample(accuracy: 20100000))!.accuracyMeters, 20100000);
  });
}
