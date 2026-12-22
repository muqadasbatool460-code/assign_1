/// A geographic coordinate, independent of any renderer and Firebase types.
/// Creation rejects invalid types, nonfinite values and out-of-range numbers.
/// Geographic validity and Web Mercator renderability are separate concerns.
class DeliveryCoordinate {
  const DeliveryCoordinate._(this.latitude, this.longitude);

  static const mercatorLimit = 85.05112878;
  final double latitude;
  final double longitude;

  static DeliveryCoordinate? tryCreate(Object? latitude, Object? longitude) {
    if (latitude is! num || longitude is! num) return null;
    final lat = latitude.toDouble();
    final lng = longitude.toDouble();
    if (!lat.isFinite || !lng.isFinite || lat.abs() > 90 || lng.abs() > 180) {
      return null;
    }
    // Do not round, wrap or clamp a persisted/selected coordinate.
    return DeliveryCoordinate._(lat, lng);
  }

  bool get displayable => latitude.abs() <= mercatorLimit;

  @override
  bool operator ==(Object other) => other is DeliveryCoordinate &&
      other.latitude == latitude && other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);
}

/// Confirmed delivery pin. Accuracy is an optional device-only estimate,
/// never a guarantee of the delivery address. No writes here.
class DeliveryLocation {
  DeliveryLocation.manual(this.coordinate)
      : source = 'manualPin', accuracyMeters = null {
    _validate();
  }

  DeliveryLocation.device(this.coordinate, {this.accuracyMeters})
      : source = 'device' {
    _validate();
  }

  static const maxAccuracyMeters = 20100000.0;
  final DeliveryCoordinate coordinate;
  final String source;
  final double? accuracyMeters;

  static bool validAccuracy(double value) =>
      value.isFinite && value > 0 && value <= maxAccuracyMeters;

  void _validate() {
    if (!coordinate.displayable) {
      throw ArgumentError('Coordinate cannot be selected on the raster map.');
    }
    if (accuracyMeters != null && !validAccuracy(accuracyMeters!)) {
      throw ArgumentError('Invalid horizontal accuracy estimate.');
    }
  }

  Map<String, Object> toMap() => {
    'latitude': coordinate.latitude,
    'longitude': coordinate.longitude,
    'source': source,
    'accuracyMeters': ?accuracyMeters,
  };

  static DeliveryLocation? tryFromManualMap(Object? value) {
    final parsed = tryFromMap(value);
    return parsed?.source == 'manualPin' ? parsed : null;
  }

  static DeliveryLocation? tryFromMap(Object? value) {
    if (value is! Map<String, dynamic> ||
        !value.containsKey('latitude') || !value.containsKey('longitude') ||
        !value.containsKey('source')) {
      return null;
    }
    final coordinate = DeliveryCoordinate.tryCreate(value['latitude'], value['longitude']);
    if (coordinate == null || !coordinate.displayable) return null;
    final source = value['source'];
    if (source is! String) return null;
    if (source == 'manualPin') {
      if (value.length != 3) return null;
      return DeliveryLocation.manual(coordinate);
    }
    if (source != 'device') return null;
    if (!value.containsKey('accuracyMeters')) {
      return value.length == 3 ? DeliveryLocation.device(coordinate) : null;
    }
    final accuracy = value['accuracyMeters'];
    if (value.length != 4 || accuracy is! num || !validAccuracy(accuracy.toDouble())) {
      return null;
    }
    return DeliveryLocation.device(coordinate, accuracyMeters: accuracy.toDouble());
  }

  @override
  bool operator ==(Object other) => other is DeliveryLocation &&
      coordinate == other.coordinate && source == other.source &&
      accuracyMeters == other.accuracyMeters;

  @override
  int get hashCode => Object.hash(coordinate, source, accuracyMeters);
}
