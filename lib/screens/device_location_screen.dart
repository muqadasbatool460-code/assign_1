// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/device_location_fix.dart';
import '../services/device_location_platform.dart';
import '../services/firebase_location_session.dart';
import '../services/geolocator_device_location.dart';
import '../services/location_service.dart';
import '../services/map_provider.dart';
import '../widgets/location_pin_preview.dart';
import 'location_picker_preview_screen.dart';

/// Phase 13 diagnostic/preview route. It never sends the fix to a map,
/// geocoder, profile, order, or storage. The integrated picker is separate.
class DeviceLocationScreen extends StatefulWidget {
  const DeviceLocationScreen({super.key, required this.platform,
    required this.session, this.mapConfig,
    this.acquisitionTimeout = const Duration(seconds: 15),
    this.platformTimeout = const Duration(seconds: 5),
    this.now});

  factory DeviceLocationScreen.live({Key? key, LocationSession? session}) => DeviceLocationScreen(
    key: key,
    platform: const GeolocatorDeviceLocation(),
    session: session ?? FirebaseLocationSession.capture(),
  );

  final DeviceLocationPlatform platform;
  final LocationSession session;
  final MapProviderConfig? mapConfig;
  final Duration acquisitionTimeout;
  final Duration platformTimeout;
  final DateTime Function()? now;

  @override
  State<DeviceLocationScreen> createState() => _DeviceLocationScreenState();
}

class _DeviceLocationScreenState extends State<DeviceLocationScreen>
    with WidgetsBindingObserver {
  late final LocationService _location;
  bool _openingManual = false;
  bool _routeEnded = false;

  @override
  void initState() {
    super.initState();
    _location = LocationService(platform: widget.platform, session: widget.session,
      acquisitionTimeout: widget.acquisitionTimeout,
      platformTimeout: widget.platformTimeout, now: widget.now);
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null) {
      _location.updateForeground(lifecycle == AppLifecycleState.resumed);
    }
  }

  @override
  void didUpdateWidget(covariant DeviceLocationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session) ||
        !identical(oldWidget.platform, widget.platform)) {
      _routeEnded = true;
      _location.cancel();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _location.updateForeground(state == AppLifecycleState.resumed,
      mayBePermissionDialog: state == AppLifecycleState.inactive);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _location.dispose();
    super.dispose();
  }

  Future<void> _acquire() async {
    if (_routeEnded || ModalRoute.of(context)?.isCurrent != true || _openingManual) return;
    await _location.acquire();
  }

  Future<void> _openSettings({required bool location}) async {
    if (_routeEnded) return;
    final opened = await _location.openSettings(location: location);
    if (!mounted || _routeEnded || !_location.sessionActive) return;
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not open settings. Open them on your device, then try again.')));
    }
  }

  Future<void> _manual() async {
    if (_routeEnded || _openingManual || !_location.sessionActive) return;
    _location.cancel();
    final session = widget.session;
    final platform = widget.platform;
    final mapConfig = widget.mapConfig;
    setState(() => _openingManual = true);
    try {
      // No GPS result or coordinates are passed to either map mode.
      await Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => LocationPickerPreviewScreen(config: mapConfig,
          session: session, platform: platform, liveAssistance: true)));
    } catch (_) {
      if (mounted && !_routeEnded && _location.sessionActive) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not open the manual map picker.')));
      }
    } finally {
      if (mounted) setState(() => _openingManual = false);
    }
  }

  String _message(LocationStatus status) => switch (status) {
    LocationStatus.idle => 'Ready to request your location.',
    LocationStatus.checking => 'Checking location service and permission…',
    LocationStatus.requestingPermission => 'Choose whether to allow location access.',
    LocationStatus.locating => 'Getting a single device location…',
    LocationStatus.ready => 'Location sample received. Review the accuracy below.',
    LocationStatus.denied => _location.usesBrowserPermission
      ? 'Location denied. Allow location in Chrome site permissions, then retry or use a manual address.'
      : 'Location access was denied. Try again, open app settings or use a manual address.',
    LocationStatus.permanentlyDenied => _location.usesBrowserPermission
      ? 'Location is blocked. Open Chrome site permissions, set Location to Allow, then try again.'
      : 'Location permission is blocked. Enable location access in app settings, return here and try again.',
    LocationStatus.serviceDisabled => 'Device location is turned off. Enable it in location settings, then try again.',
    LocationStatus.timeout => 'Location took too long. Try again in an area with better reception or use a manual address.',
    LocationStatus.invalidFix => 'The device returned an invalid or outdated location. Try again or use a manual address.',
    LocationStatus.unsupported => 'Device location is unavailable. Use Android or Chrome on localhost or HTTPS, with location enabled.',
    LocationStatus.failure => 'Could not obtain a location. Try again or use a manual address.',
    LocationStatus.cancelled => 'Location request stopped. Tap Use current location to try again.',
    LocationStatus.sessionEnded => 'Your session has ended. Sign in again to use location.',
  };

  Widget _sample(BuildContext context, DeviceLocationFix fix) {
    final theme = Theme.of(context);
    final accuracy = fix.accuracyMeters;
    final permission = switch (fix.precision) {
      DevicePrecision.approximate => 'Approximate location permission',
      DevicePrecision.precise => 'Precise location permission',
      DevicePrecision.unknown => 'Permission precision unknown',
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LocationPinPreview(coordinate: fix.coordinate, selectedTitle: 'Device location sample'),
      const SizedBox(height: 12),
      Text(permission, key: const ValueKey('device-permission-precision'),
        style: theme.textTheme.titleSmall),
      Text(accuracy == null ? 'Estimated accuracy: unavailable'
        : 'Estimated horizontal accuracy: ±${accuracy.toStringAsFixed(1)} m',
        key: const ValueKey('device-accuracy')),
      if (fix.needsRefinement) ...[
        const SizedBox(height: 8),
        Text(fix.coordinate.displayable
          ? 'This sample may not identify your exact delivery point. Refine the address manually.'
          : 'This coordinate is outside the map renderer’s displayable latitude.',
          key: const ValueKey('device-refinement'),
          style: TextStyle(color: theme.colorScheme.onSurface)),
      ],
      const SizedBox(height: 8),
      const Text('This is a one-time sample, not live tracking or a saved delivery address.'),
      TextButton(key: const ValueKey('device-clear'),
        onPressed: _location.clear, child: const Text('Clear sample')),
    ]);
  }

  @override
  Widget build(BuildContext context) => PopScope<void>(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) _location.cancel();
    },
    child: Scaffold(
      appBar: AppBar(title: const Text('Device location')),
      body: SafeArea(child: ListenableBuilder(listenable: _location,
        builder: (context, _) {
          if (_routeEnded) {
            return const Center(child: Padding(padding: EdgeInsets.all(24),
              child: Text('Your session has ended. Sign in again to use location.')));
          }
          final theme = Theme.of(context);
          final status = _location.status;
          final fix = _location.fix;
          final running = _location.busy &&
              (status == LocationStatus.checking ||
               status == LocationStatus.requestingPermission ||
               status == LocationStatus.locating);
          return Center(child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.my_location, size: 56, color: theme.colorScheme.primary),
                  const SizedBox(height: 16),
                  Text('Use your current location', style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  const Text('ShopEase requests location only when you tap the button. '
                    'You can allow approximate access or continue with a manually entered address. '
                    'This preview does not share or save your location.'),
                  const SizedBox(height: 16),
                  Material(color: theme.colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(padding: const EdgeInsets.all(12),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (running)
                          const SizedBox(width: 22, height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        else
                          Icon(status == LocationStatus.ready ? Icons.check_circle_outline
                            : Icons.info_outline, color: theme.colorScheme.primary),
                        const SizedBox(width: 12),
                        Expanded(child: Semantics(liveRegion: true,
                          child: Text(_message(status), key: const ValueKey('device-status')))),
                      ]))),
                  const SizedBox(height: 16),
                  if (fix != null) _sample(context, fix),
                  if (_location.requiresRestart)
                    const Text('The location request could not be stopped cleanly. Close this screen before trying again.'),
                  FilledButton.icon(key: const ValueKey('device-acquire'),
                    onPressed: _location.canAcquire && !_openingManual ? _acquire : null,
                    icon: const Icon(Icons.my_location),
                    label: Text(status == LocationStatus.idle || status == LocationStatus.ready
                      ? 'Use current location' : 'Try again')),
                  if (running)
                    OutlinedButton(key: const ValueKey('device-cancel'),
                      onPressed: _location.cancel, child: const Text('Cancel location request')),
                  if (!_location.usesBrowserPermission && (status == LocationStatus.denied || status == LocationStatus.permanentlyDenied))
                    OutlinedButton.icon(key: const ValueKey('device-app-settings'),
                      onPressed: _location.canOpenSettings ?
                        () => _openSettings(location: false) : null,
                      icon: const Icon(Icons.settings), label: const Text('Open app settings')),
                  if (!_location.usesBrowserPermission && status == LocationStatus.serviceDisabled)
                    OutlinedButton.icon(key: const ValueKey('device-location-settings'),
                      onPressed: _location.canOpenSettings ?
                        () => _openSettings(location: true) : null,
                      icon: const Icon(Icons.location_on_outlined), label: const Text('Open location settings')),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(key: const ValueKey('device-manual'),
                    onPressed: _openingManual || !_location.sessionActive ? null : _manual,
                    icon: const Icon(Icons.map_outlined), label: const Text('Manual map picker')),
                  const SizedBox(height: 8),
                  const Text('You can always go back and type your delivery address in Profile or Checkout, even without location access.'),
                ])),
          ));
        })),
    ),
  );
}
