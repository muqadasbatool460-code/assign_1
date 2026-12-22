import '../models/delivery_location.dart';
import '../models/delivery_address_draft.dart';
import '../models/device_location_fix.dart';
import 'map_provider.dart';

enum PinSelectionScope { classroom, delivery }

/// Deliberately confirmed result. Classroom practice can never yield a real
/// delivery location or address. Address text is optional, locally reviewed.
class ManualPinSelection {
  const ManualPinSelection._(this.coordinate, this.scope, this._location,
    this.address);

  factory ManualPinSelection.existingDelivery(DeliveryLocation location, {
    DeliveryAddressDraft? address,
  }) => ManualPinSelection._(location.coordinate, PinSelectionScope.delivery,
      location, address);

  final DeliveryCoordinate coordinate;
  final PinSelectionScope scope;
  final DeliveryLocation? _location;
  final DeliveryAddressDraft? address;

  bool get isClassroom => scope == PinSelectionScope.classroom;
  DeliveryLocation? get deliveryLocation => isClassroom ? null : _location;
}

/// Single-route edit transaction. GPS fixes are candidates, never automatic
/// confirmations. A manually repositioned pin loses device provenance/accuracy.
class ManualPinDraft {
  ManualPinDraft({required this.config, ManualPinSelection? initial,
    DeliveryAddressDraft? initialAddress, DateTime Function()? now})
      : _now = now ?? DateTime.now,
        scope = config.isDemo ? PinSelectionScope.classroom : PinSelectionScope.delivery {
    if (config.available && initial != null && initial.scope == scope &&
        initial.coordinate.displayable) {
      _candidate = initial.coordinate;
      _location = initial.deliveryLocation;
      _address = initial.isClassroom ? null : initial.address;
    }
    if (config.available && scope == PinSelectionScope.delivery &&
        initialAddress != null && _address == null) {
      _address = initialAddress;
      _reviewedAddress = false;
    }
  }

  final MapProviderConfig config;
  final PinSelectionScope scope;
  final DateTime Function() _now;
  DeliveryCoordinate? _candidate;
  DeliveryLocation? _location;
  DeviceLocationFix? _deviceFix;
  DeliveryAddressDraft? _address;
  bool _reviewedAddress = true;
  bool _mapReady = false;
  bool _finished = false;

  DeliveryCoordinate? get candidate => _candidate;
  DeliveryLocation? get candidateLocation => _location;
  DeviceLocationFix? get deviceFix => _deviceFix;
  DeliveryAddressDraft? get address => _address;
  bool get addressNeedsReview => _address != null && !_reviewedAddress;
  bool get deviceFixExpired => _deviceFix != null && !_deviceFix!.isFresh(_now());
  bool get canSelect => config.available && _mapReady && !_finished;
  bool get canConfirm => canSelect && _candidate != null && !deviceFixExpired;

  void setMapReady(bool ready) {
    if (!_finished) _mapReady = ready;
  }

  void _changeCandidate(DeliveryCoordinate coordinate) {
    // Never silently bind old address text to a new candidate.
    if (_candidate != coordinate && _address != null) _reviewedAddress = false;
    _candidate = coordinate;
  }

  bool select(DeliveryCoordinate coordinate) {
    if (!canSelect || !coordinate.displayable) return false;
    _changeCandidate(coordinate);
    _deviceFix = null;
    _location = scope == PinSelectionScope.delivery ? DeliveryLocation.manual(coordinate) : null;
    return true;
  }

  bool selectDevice(DeviceLocationFix fix) {
    if (!canSelect || scope != PinSelectionScope.delivery ||
        !fix.coordinate.displayable || !fix.isFresh(_now())) {
      return false;
    }
    _changeCandidate(fix.coordinate);
    _deviceFix = fix;
    _location = DeliveryLocation.device(fix.coordinate, accuracyMeters: fix.accuracyMeters);
    return true;
  }

  /// Address text is attached only after an explicit review for this pin.
  bool reviewAddress(DeliveryCoordinate coordinate, DeliveryAddressDraft? address) {
    if (!canSelect || scope != PinSelectionScope.delivery ||
        coordinate != _candidate) {
      return false;
    }
    _address = address;
    _reviewedAddress = true;
    return true;
  }

  void clear() {
    if (!_finished) {
      _candidate = null;
      _location = null;
      _deviceFix = null;
      if (_address != null) _reviewedAddress = false;
    }
  }

  ManualPinSelection? confirm() {
    final candidate = _candidate;
    if (!canConfirm || candidate == null) return null;
    _finished = true;
    return ManualPinSelection._(candidate, scope, _location,
      scope == PinSelectionScope.delivery && _reviewedAddress ? _address : null);
  }

  void cancel() {
    _finished = true;
    _mapReady = false;
    _candidate = null;
    _location = null;
    _deviceFix = null;
    _address = null;
  }
}
