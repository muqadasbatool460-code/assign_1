import 'dart:async';
import 'dart:math' as math;
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/delivery_location.dart';
import '../models/delivery_address_draft.dart';
import '../models/device_location_fix.dart';
import '../services/address_geocoder.dart';
import '../services/device_location_platform.dart';
import '../services/location_service.dart';
import '../services/manual_pin_selection.dart';
import '../services/map_provider.dart';
import '../widgets/delivery_map.dart';
import '../widgets/location_pin_preview.dart';
import '../widgets/map_surface.dart';
import 'delivery_address_review_screen.dart';

/// Reusable manual picker with optional authenticated GPS/address assistance.
/// Demo mode remains isolated. Draft changes are local until confirmation.
class ManualLocationPickerScreen extends StatefulWidget {
  const ManualLocationPickerScreen({super.key, required this.config,
    this.initial, this.initialAddress, this.surfaceBuilder = buildRasterMapSurface,
    this.loadTimeout = MapProviderConfig.loadingTimeout,
    this.session, this.platform, this.geocoder, this.now,
    this.requireReviewedAddress = false,
    this.acquisitionTimeout = const Duration(seconds: 15)});
  final MapProviderConfig config;
  final ManualPinSelection? initial;
  final DeliveryAddressDraft? initialAddress;
  final MapSurfaceBuilder surfaceBuilder;
  final Duration loadTimeout;
  final LocationSession? session;
  final DeviceLocationPlatform? platform;
  final AddressGeocoder? geocoder;
  final DateTime Function()? now;
  final bool requireReviewedAddress;
  final Duration acquisitionTimeout;

  @override
  State<ManualLocationPickerScreen> createState() =>
      _ManualLocationPickerScreenState();
}

class _ManualLocationPickerScreenState extends State<ManualLocationPickerScreen>
    with WidgetsBindingObserver {
  late ManualPinDraft _draft;
  LocationService? _location;
  StreamSubscription<bool>? _sessionChanges;
  MapViewport? _cameraRequest;
  Timer? _expiry;
  bool _closing = false, _ended = false, _reviewing = false;
  int _gpsGeneration = 0;
  String? _gpsMessage;
  DateTime _now() => widget.now?.call() ?? DateTime.now();
  bool get _assistance => widget.config.available && !widget.config.isDemo && widget.session != null;
  bool get _active => mounted && !_closing && !_ended &&
      (widget.session?.isCurrent ?? true);

  @override
  void initState() {
    super.initState();
    _draft = ManualPinDraft(config: widget.config, initial: widget.initial,
      initialAddress: widget.initialAddress, now: _now);
    _attachLocation();
    WidgetsBinding.instance.addObserver(this);
  }

  void _attachLocation() {
    final session = widget.session;
    final platform = widget.platform;
    _ended = session != null && !session.isCurrent;
    if (session != null) {
      _sessionChanges = session.changes.listen((valid) {
        if (!valid) _endSession();
      }, onError: (Object _) => _endSession());
    }
    if (session != null && platform != null) {
      _location = LocationService(platform: platform, session: session,
        acquisitionTimeout: widget.acquisitionTimeout, now: _now);
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (lifecycle != null) {
        _location!.updateForeground(lifecycle == AppLifecycleState.resumed);
      }
      _location!.addListener(_locationChanged);
    }
  }

  void _detachLocation() {
    final sessionChanges = _sessionChanges;
    _sessionChanges = null;
    if (sessionChanges != null) {
      unawaited(sessionChanges.cancel().catchError((Object _) {}));
    }
    _location?.removeListener(_locationChanged);
    _location?.dispose();
    _location = null;
  }

  void _locationChanged() {
    if (!mounted || _closing || _ended) return;
    if (_location?.sessionActive == false) {
      _endSession();
      return;
    }
    setState(() {});
  }

  void _endSession() {
    if (!mounted || _ended) return;
    _ended = true;
    _gpsGeneration++;
    _expiry?.cancel();
    _location?.cancel();
    setState(() {
      _draft.cancel();
      _cameraRequest = null;
      _gpsMessage = null;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed &&
        !(state == AppLifecycleState.inactive &&
          (_location?.status == LocationStatus.requestingPermission ||
            (_location?.usesBrowserPermission == true && _location?.status == LocationStatus.locating)))) {
      _gpsGeneration++;
    }
    _location?.updateForeground(state == AppLifecycleState.resumed,
      mayBePermissionDialog: state == AppLifecycleState.inactive);
    if (state == AppLifecycleState.resumed && mounted && !_closing) setState(() {});
  }

  @override
  void didUpdateWidget(covariant ManualLocationPickerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final a = oldWidget.config;
    final b = widget.config;
    if (a.mode != b.mode || a.tileUrl != b.tileUrl ||
        a.attribution != b.attribution || a.attributionUrl != b.attributionUrl ||
        a.problem != b.problem ||
        !identical(oldWidget.session, widget.session) ||
        !identical(oldWidget.platform, widget.platform)) {
      // No consent, GPS, address or camera state survives a provider/session change.
      _gpsGeneration++;
      _expiry?.cancel();
      _detachLocation();
      _draft.cancel();
      _draft = ManualPinDraft(config: b, now: _now);
      _cameraRequest = null;
      _gpsMessage = null;
      _attachLocation();
    }
  }

  void _availability(bool ready) {
    if (!_active || _draft.canSelect == ready) return;
    if (!ready) _stopGps();
    setState(() => _draft.setMapReady(ready));
  }

  void _stopGps() {
    _gpsGeneration++;
    if (_location?.busy == true) {
      _location?.cancel();
    } else if (_location?.fix != null) {
      _location?.clear();
    }
  }

  void _select(DeliveryCoordinate coordinate) {
    if (!_active || !_draft.canSelect || _reviewing) return;
    _stopGps();
    _expiry?.cancel();
    setState(() {
      _draft.select(coordinate);
      _cameraRequest = null;
      _gpsMessage = null;
    });
  }

  Future<void> _useCurrentLocation() async {
    final service = _location;
    if (!_active || !_assistance || !_draft.canSelect || _reviewing ||
        service == null || !service.canAcquire ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final generation = ++_gpsGeneration;
    setState(() => _gpsMessage = null);
    await service.acquire();
    if (!mounted) return;
    if (!_active || generation != _gpsGeneration || !_assistance ||
        !_draft.canSelect || _reviewing || !identical(service, _location) ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final fix = service.fix;
    if (fix == null) return;
    if (!_draft.selectDevice(fix)) {
      setState(() => _gpsMessage = 'This location is outdated or outside the map. Choose a manual pin or try again.');
      return;
    }
    _expiry?.cancel();
    final remaining = fix.timestamp.add(DeviceLocationFix.maxSampleAge).difference(_now());
    _expiry = Timer(remaining.isNegative ? Duration.zero :
        remaining + const Duration(milliseconds: 1), () {
      if (_active && identical(_draft.deviceFix, fix)) setState(() {});
    });
    setState(() {
      _cameraRequest = MapViewport(fix.coordinate.latitude, fix.coordinate.longitude,
        fix.needsRefinement ? 13.0 : 16.0);
      _gpsMessage = 'Device pin placed. Review or move it before confirming.';
    });
  }

  Future<void> _settings({required bool location}) async {
    final service = _location;
    if (!_active || service == null) return;
    final opened = await service.openSettings(location: location);
    if (!mounted || !_active || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Could not open settings. Open them on your device and retry.')));
  }

  Future<void> _reviewAddress() async {
    final coordinate = _draft.candidate;
    final session = widget.session;
    if (!_active || !_assistance || !_draft.canSelect || coordinate == null ||
        session == null || _reviewing) {
      return;
    }
    _stopGps();
    final draft = _draft;
    setState(() => _reviewing = true);
    try {
      final result = await Navigator.of(context).push<AddressReviewResult>(
        MaterialPageRoute(builder: (_) => DeliveryAddressReviewScreen(
          coordinate: coordinate, session: session, initial: _draft.address,
          geocoder: widget.geocoder)));
      // The map cannot be edited while review is covering it; recheck scope,
      // session and exact candidate on return, rather than attach stale text.
      if (!mounted) return;
      if (!_active || !_assistance || result == null ||
          !identical(session, widget.session) || !identical(draft, _draft) ||
          coordinate != _draft.candidate) {
        return;
      }
      if (!_draft.reviewAddress(coordinate, result.address)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Map is not ready. Retry the map and review the address again.')));
      }
      setState(() {});
    } catch (_) {
      if (mounted && _active) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open address review.')));
      }
    } finally {
      if (mounted) setState(() => _reviewing = false);
    }
  }

  void _clear() {
    if (!_active) return;
    _stopGps();
    _expiry?.cancel();
    setState(() {
      _draft.clear();
      _cameraRequest = null;
      _gpsMessage = null;
    });
  }

  bool get _reviewComplete => !widget.requireReviewedAddress ||
      (_draft.address?.isComplete == true && !_draft.addressNeedsReview);

  void _confirm() {
    if (!_active || _reviewing || !_reviewComplete) return;
    final result = _draft.confirm();
    if (result == null) {
      setState(() {});
      return;
    }
    _closing = true;
    _stopGps();
    _expiry?.cancel();
    Navigator.of(context).pop<ManualPinSelection>(result);
  }

  void _discard() {
    if (_closing) return;
    _closing = true;
    _stopGps();
    _expiry?.cancel();
    _draft.cancel();
  }

  void _cancel() {
    if (_closing) return;
    _discard();
    Navigator.of(context).pop<ManualPinSelection>();
  }

  @override
  void dispose() {
    _discard();
    WidgetsBinding.instance.removeObserver(this);
    _detachLocation();
    super.dispose();
  }

  String _locationStatus(LocationStatus status) => switch (status) {
    LocationStatus.idle => '',
    LocationStatus.checking => 'Checking location access…',
    LocationStatus.requestingPermission => 'Choose location permission.',
    LocationStatus.locating => 'Getting one device location…',
    LocationStatus.ready => '',
    LocationStatus.denied => _location?.usesBrowserPermission == true
      ? 'Location denied. Allow Location in Chrome site permissions, retry, or place a pin manually.'
      : 'Location denied. Retry, open settings, or place a pin manually.',
    LocationStatus.permanentlyDenied => _location?.usesBrowserPermission == true
      ? 'Location blocked. Enable Location in Chrome site permissions.'
      : 'Location blocked. Enable access in app settings.',
    LocationStatus.serviceDisabled => 'Device location is off. Enable it in location settings.',
    LocationStatus.timeout => 'Location timed out. Try again or select manually.',
    LocationStatus.invalidFix => 'Location was invalid or outdated. Try again or select manually.',
    LocationStatus.unsupported => 'Device location is unavailable here. Select manually.',
    LocationStatus.failure => 'Could not obtain location. Try again or select manually.',
    LocationStatus.cancelled => '',
    LocationStatus.sessionEnded => 'Session ended.',
  };

  Widget _locationControls(BuildContext context) {
    final service = _location;
    final status = service?.status;
    final fix = _draft.deviceFix;
    final estimate = _draft.candidateLocation?.accuracyMeters;
    final isDevice = _draft.candidateLocation?.source == 'device';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (service != null)
        OutlinedButton.icon(key: const ValueKey('picker-current-location'),
          onPressed: _active && _draft.canSelect && service.canAcquire && !_reviewing ?
            _useCurrentLocation : null,
          icon: const Icon(Icons.my_location), label: const Text('Use current location')),
      if (status != null && _locationStatus(status).isNotEmpty)
        Semantics(liveRegion: true, child: Text(_locationStatus(status),
          key: const ValueKey('picker-gps-status'))),
      if (service?.busy == true)
        TextButton(key: const ValueKey('picker-cancel-gps'), onPressed: () {
          _stopGps();
          setState(() => _gpsMessage = null);
        }, child: const Text('Cancel location request')),
      if (service?.requiresRestart == true)
        const Text('Location could not stop cleanly. Reopen the picker to retry.'),
      if (service?.usesBrowserPermission != true &&
          (status == LocationStatus.denied || status == LocationStatus.permanentlyDenied))
        TextButton(key: const ValueKey('picker-app-settings'),
          onPressed: service?.canOpenSettings == true ? () => _settings(location: false) : null,
          child: const Text('Open app settings')),
      if (service?.usesBrowserPermission != true && status == LocationStatus.serviceDisabled)
        TextButton(key: const ValueKey('picker-location-settings'),
          onPressed: service?.canOpenSettings == true ? () => _settings(location: true) : null,
          child: const Text('Open location settings')),
      if (_gpsMessage != null) Text(_gpsMessage!),
      if (isDevice) ...[
        Text(fix?.precision == DevicePrecision.approximate ? 'Approximate device location'
          : fix?.precision == DevicePrecision.precise ? 'Device location (precise permission)'
          : 'Device-derived pin', key: const ValueKey('picker-gps-precision')),
        Text(estimate == null ? 'Estimated accuracy: unknown'
          : 'Estimated horizontal accuracy: ±${estimate.toStringAsFixed(1)} m',
          key: const ValueKey('picker-gps-accuracy')),
        if (fix?.needsRefinement == true)
          const Text('Refine the pin manually if this estimate is not accurate enough.'),
        if (_draft.deviceFixExpired)
          const Text('Device sample expired. Request a fresh fix or tap the map to select manually.',
            key: ValueKey('picker-gps-expired')),
      ],
      if (_draft.address != null) ...[
        const SizedBox(height: 4),
        Text(_draft.addressNeedsReview ? 'Pin changed. Review the address again.'
          : 'Reviewed address', key: const ValueKey('picker-address-state'),
          style: Theme.of(context).textTheme.titleSmall),
        if (_draft.address!.city.isNotEmpty) Text(_draft.address!.city),
        if (_draft.address!.street.isNotEmpty) Text(_draft.address!.street),
      ],
      OutlinedButton.icon(key: const ValueKey('picker-review-address'),
        onPressed: _active && _draft.canSelect && _draft.candidate != null && !_reviewing ?
          _reviewAddress : null,
        icon: const Icon(Icons.edit_location_alt_outlined),
        label: Text(_draft.address == null ? 'Review or suggest address' : 'Edit address')),
    ]);
  }

  Widget _panel(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    elevation: 3,
    child: Padding(padding: const EdgeInsets.all(12), child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Tap the map to place or move the pin, or pan and use the center control.',
          style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        LocationPinPreview(coordinate: _draft.candidate,
          isClassroom: widget.config.isDemo),
        if (_draft.candidate != null && !_draft.canSelect)
          const Padding(padding: EdgeInsets.only(top: 6),
            child: Text('Wait for the map to load or retry before confirming.')),
        if (_assistance) _locationControls(context),
        if (widget.requireReviewedAddress && !_reviewComplete)
          const Padding(padding: EdgeInsets.only(top: 8),
            child: Text('Review both city and street for this pin before confirming.',
              key: ValueKey('picker-review-required'))),
        Wrap(alignment: WrapAlignment.end, spacing: 4, children: [
          TextButton(key: const ValueKey('picker-clear'),
            onPressed: _draft.candidate == null ? null : _clear, child: const Text('Clear')),
          TextButton(key: const ValueKey('picker-cancel'),
            onPressed: _cancel, child: const Text('Cancel')),
          FilledButton(
            key: const ValueKey('picker-confirm'),
            onPressed: _draft.canConfirm && _active && !_reviewing && _reviewComplete ? _confirm : null,
            child: Text(widget.config.isDemo ? 'Confirm demo pin' : 'Confirm pin',
              textAlign: TextAlign.center)),
        ]),
      ],
    )),
  );

  @override
  Widget build(BuildContext context) => PopScope<ManualPinSelection>(
    onPopInvokedWithResult: (didPop, _) { if (didPop) _discard(); },
    child: Scaffold(
      appBar: AppBar(title: Text(widget.config.isDemo ?
        'Practice location picker' : 'Select delivery location')),
      body: !_active ? const Center(child: Text('Your session has ended.')) :
        SafeArea(child: LayoutBuilder(builder: (context, constraints) {
        final landscape = constraints.maxWidth >= 520 && constraints.maxHeight < 500;
        return Flex(
          direction: landscape ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          Expanded(child: DeliveryMap(
            config: widget.config,
            surfaceBuilder: widget.surfaceBuilder,
            loadTimeout: widget.loadTimeout,
            selectedPin: _draft.candidate,
            destinationIsActive: () => _active,
            cameraRequest: _assistance ? _cameraRequest : null,
            onPinSelected: _select,
            onSelectionAvailabilityChanged: _availability,
          )),
          ConstrainedBox(
            constraints: landscape
              ? BoxConstraints(maxWidth: math.min(340.0, constraints.maxWidth * 0.43))
              : BoxConstraints(maxHeight: math.min(_assistance ? 310.0 : 240.0,
                constraints.maxHeight * 0.48)),
            child: SingleChildScrollView(child: _panel(context)),
          ),
        ]);
      })),
    ),
  );
}

/// Reusable structured result for future profile and checkout integrations.
Future<ManualPinSelection?> pickDeliverySelection(BuildContext context, {
  required MapProviderConfig config,
  DeliveryLocation? initial,
  DeliveryAddressDraft? initialAddress,
  MapSurfaceBuilder surfaceBuilder = buildRasterMapSurface,
  LocationSession? session,
  DeviceLocationPlatform? platform,
  AddressGeocoder? geocoder,
  bool requireReviewedAddress = false,
}) async {
  if (!config.available || config.isDemo) return null;
  if (session != null && !session.isCurrent) return null;
  if (requireReviewedAddress && session == null) return null;
  final result = await Navigator.of(context).push<ManualPinSelection>(
    MaterialPageRoute(builder: (_) => ManualLocationPickerScreen(
      config: config,
      initial: initial == null ? null : ManualPinSelection.existingDelivery(initial),
      initialAddress: initialAddress,
      requireReviewedAddress: requireReviewedAddress,
      surfaceBuilder: surfaceBuilder, session: session, platform: platform, geocoder: geocoder,
    )));
  if (session != null && !session.isCurrent) return null;
  if (requireReviewedAddress && result?.address?.isComplete != true) return null;
  return result?.isClassroom == false ? result : null;
}

/// Retain the Phase 12 typed pin-only convenience API.
Future<DeliveryLocation?> pickDeliveryLocation(BuildContext context, {
  required MapProviderConfig config,
  DeliveryLocation? initial,
  MapSurfaceBuilder surfaceBuilder = buildRasterMapSurface,
  LocationSession? session,
  DeviceLocationPlatform? platform,
  AddressGeocoder? geocoder,
}) async {
  final result = await pickDeliverySelection(context, config: config, initial: initial,
    surfaceBuilder: surfaceBuilder, session: session, platform: platform, geocoder: geocoder);
  return result?.deliveryLocation;
}
