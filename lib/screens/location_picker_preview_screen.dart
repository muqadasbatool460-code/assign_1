import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/address_geocoder.dart';
import '../services/device_location_platform.dart';
import '../services/firebase_location_session.dart';
import '../services/geolocator_device_location.dart';
import '../services/manual_pin_selection.dart';
import '../services/map_provider.dart';
import '../services/native_address_geocoder.dart';
import '../widgets/location_pin_preview.dart';
import '../widgets/map_surface.dart';
import 'manual_location_picker_screen.dart';

/// Reachable session-only preview. No profile or order is mutated.
class LocationPickerPreviewScreen extends StatefulWidget {
  const LocationPickerPreviewScreen({super.key, this.config,
    this.surfaceBuilder = buildRasterMapSurface, this.liveAssistance = false,
    this.session, this.platform, this.geocoder});
  final MapProviderConfig? config;
  final MapSurfaceBuilder surfaceBuilder;
  final bool liveAssistance;
  final LocationSession? session;
  final DeviceLocationPlatform? platform;
  final AddressGeocoder? geocoder;

  @override
  State<LocationPickerPreviewScreen> createState() => _LocationPickerPreviewScreenState();
}

class _LocationPickerPreviewScreenState extends State<LocationPickerPreviewScreen> {
  late final MapProviderConfig _config = widget.config ?? MapProviderConfig.fromEnvironment();
  ManualPinSelection? _selection;
  LocationSession? _session;
  DeviceLocationPlatform? _platform;
  AddressGeocoder? _geocoder;
  StreamSubscription<bool>? _sessionChanges;
  bool _opening = false, _ended = false;
  bool get _active => !_ended && (_session?.isCurrent ?? true);

  @override
  void initState() {
    super.initState();
    // An explicitly supplied owner session always scopes the route. In
    // demo/disabled mode, never initialize native location or geocoding.
    _session = widget.session;
    if (_config.available && !_config.isDemo) {
      _platform = widget.platform;
      _geocoder = widget.geocoder;
      if (widget.liveAssistance) {
        try {
          _session ??= FirebaseLocationSession.capture();
          _platform ??= const GeolocatorDeviceLocation();
          _geocoder ??= const NativeAddressGeocoder(
            approved: bool.fromEnvironment('SHOPEASE_GEOCODER_APPROVED'));
        } catch (_) {
          _ended = true;
        }
      }
    }
    final session = _session;
    if (session != null) {
      _ended = _ended || !session.isCurrent;
      _sessionChanges = session.changes.listen((valid) {
        if (!valid) _endSession();
      }, onError: (Object _) => _endSession());
    }
  }

  void _endSession() {
    if (!mounted || _ended) return;
    setState(() { _ended = true; _selection = null; });
  }

  @override
  void didUpdateWidget(covariant LocationPickerPreviewScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session) ||
        !identical(oldWidget.config, widget.config) ||
        !identical(oldWidget.platform, widget.platform) ||
        !identical(oldWidget.geocoder, widget.geocoder) ||
        oldWidget.liveAssistance != widget.liveAssistance) {
      _endSession();
    }
  }

  Future<void> _open() async {
    if (_opening || !_config.available || !_active) return;
    setState(() => _opening = true);
    try {
      final result = await Navigator.of(context).push<ManualPinSelection>(
        MaterialPageRoute(builder: (_) => ManualLocationPickerScreen(
          config: _config, initial: _selection, surfaceBuilder: widget.surfaceBuilder,
          session: _session, platform: _platform, geocoder: _geocoder)));
      if (!mounted || !_active) return;
      if (result != null && result.isClassroom == _config.isDemo) {
        setState(() => _selection = result);
      }
    } catch (_) {
      if (mounted && _active) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open location picker. Try again.')));
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  void dispose() {
    final changes = _sessionChanges;
    if (changes != null) unawaited(changes.cancel().catchError((Object _) {}));
    _selection = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selection = _active ? _selection : null;
    final location = selection?.deliveryLocation;
    final address = selection?.address;
    return Scaffold(
      appBar: AppBar(title: const Text('Delivery location picker')),
      body: SafeArea(child: Center(child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.location_on_outlined, size: 56,
                color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              Text(_config.isDemo ? 'Practice with a public landmark' : 'Preview a delivery pin',
                style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(!_active ? 'Your session has ended. Sign in again.'
                : !_config.available
                ? _config.problem ?? 'Maps are not enabled. See the map setup guide.'
                : _config.isDemo
                  ? 'Classroom practice only. Do not select a private address. No delivery data is saved.'
                  : 'Preview only. Your profile and orders will not be changed.'),
              const SizedBox(height: 16),
              LocationPinPreview(coordinate: selection?.coordinate,
                isClassroom: _config.isDemo),
              if (location?.source == 'device') ...[
                const SizedBox(height: 8),
                const Text('Device-derived pin'),
                Text(location!.accuracyMeters == null ? 'Estimated accuracy: unknown'
                  : 'Estimated horizontal accuracy: ±${location.accuracyMeters!.toStringAsFixed(1)} m'),
              ],
              if (address != null) ...[
                const SizedBox(height: 8),
                Text('Reviewed address', style: Theme.of(context).textTheme.titleSmall),
                if (address.city.isNotEmpty) Text(address.city),
                if (address.street.isNotEmpty) Text(address.street),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(key: const ValueKey('preview-choose-pin'),
                onPressed: _opening || !_config.available || !_active ? null : _open,
                icon: const Icon(Icons.map_outlined),
                label: Text(selection == null ? 'Choose pin' : 'Edit pin')),
              if (selection != null)
                TextButton(key: const ValueKey('preview-clear-pin'),
                  onPressed: _opening ? null : () => setState(() => _selection = null),
                  child: const Text('Clear confirmed preview')),
            ])),
      ))),
    );
  }
}
