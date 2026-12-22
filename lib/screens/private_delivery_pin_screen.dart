// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/delivery_address_draft.dart';
import '../models/delivery_location.dart';
import '../models/device_location_fix.dart';
import '../services/device_location_platform.dart';
import '../services/location_service.dart';
import '../services/manual_pin_selection.dart';
import '../widgets/location_pin_preview.dart';

/// A private, local alternative to a configured map. It never sends a tile
/// request, opens a map or geocoder, or writes to Firebase. The parent form
/// owns the explicitly confirmed pin and address until its normal Save/Order.
class PrivateDeliveryPinScreen extends StatefulWidget {
  const PrivateDeliveryPinScreen({super.key, required this.session,
    required this.platform, this.initial, this.address, this.now});

  final LocationSession session;
  final DeviceLocationPlatform platform;
  final DeliveryLocation? initial;
  final DeliveryAddressDraft? address;
  final DateTime Function()? now;

  @override
  State<PrivateDeliveryPinScreen> createState() => _PrivateDeliveryPinScreenState();
}

class _PrivateDeliveryPinScreenState extends State<PrivateDeliveryPinScreen>
    with WidgetsBindingObserver {
  late final LocationService _location;
  late final TextEditingController _latitude, _longitude, _city, _street;
  final _form = GlobalKey<FormState>();
  DeviceLocationFix? _deviceFix;
  bool _coordinateEdited = false;
  bool _routeEnded = false;
  String? _message;
  bool _reviewed = false;

  bool get _active => mounted && !_routeEnded && _location.sessionActive && widget.session.isCurrent;
  DateTime get _now => widget.now?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    final coordinate = widget.initial?.coordinate;
    _latitude = TextEditingController(text: coordinate?.latitude.toString() ?? '');
    _longitude = TextEditingController(text: coordinate?.longitude.toString() ?? '');
    _city = TextEditingController(text: widget.address?.city ?? '');
    _street = TextEditingController(text: widget.address?.street ?? '');
    _location = LocationService(platform: widget.platform, session: widget.session,
      now: widget.now);
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null) _location.updateForeground(state == AppLifecycleState.resumed);
  }

  @override
  void didUpdateWidget(covariant PrivateDeliveryPinScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.session, oldWidget.session) ||
        !identical(widget.platform, oldWidget.platform)) {
      _routeEnded = true;
      _location.cancel();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _location.updateForeground(state == AppLifecycleState.resumed,
      mayBePermissionDialog: state == AppLifecycleState.inactive);
    // Clear transient device coordinates when backgrounding invalidates the fix.
    if (state != AppLifecycleState.resumed && _deviceFix != null &&
        _location.fix == null && mounted) {
      setState(() {
        _deviceFix = null;
        _latitude.clear();
        _longitude.clear();
        _reviewed = false;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _location.dispose();
    for (final field in [_latitude, _longitude, _city, _street]) {
      field.dispose();
    }
    super.dispose();
  }

  DeliveryCoordinate? get _coordinate {
    final result = DeliveryCoordinate.tryCreate(double.tryParse(_latitude.text.trim()),
      double.tryParse(_longitude.text.trim()));
    return result?.displayable == true ? result : null;
  }

  void _edited({required bool coordinate}) {
    setState(() {
      if (coordinate) {
        _coordinateEdited = true;
        _deviceFix = null;
      }
      _reviewed = false;
      _message = null;
    });
  }

  Future<void> _acquire() async {
    if (!_active || !_location.canAcquire || ModalRoute.of(context)?.isCurrent != true) return;
    FocusScope.of(context).unfocus();
    setState(() { _message = null; });
    await _location.acquire();
    if (!mounted || !_active || ModalRoute.of(context)?.isCurrent != true) return;
    final fix = _location.fix;
    if (fix == null || !fix.coordinate.displayable || !fix.isFresh(_now)) return;
    setState(() {
      _latitude.text = fix.coordinate.latitude.toString();
      _longitude.text = fix.coordinate.longitude.toString();
      _deviceFix = fix;
      _coordinateEdited = true;
      _reviewed = false;
    });
  }

  void _confirm() {
    if (!_active || _location.busy || !_reviewed || ModalRoute.of(context)?.isCurrent != true) return;
    if (_form.currentState?.validate() != true) return;
    final coordinate = _coordinate;
    final address = DeliveryAddressDraft.tryCreate(_city.text, _street.text);
    if (coordinate == null || address?.isComplete != true) return;
    final fix = _deviceFix;
    if (fix != null && (!fix.isFresh(_now) || _location.fix != fix)) {
      setState(() {
        _message = 'This device sample expired or was cleared. Request a new one or edit the coordinates manually.';
        _reviewed = false;
      });
      return;
    }
    final prior = widget.initial;
    final pin = fix != null
        ? DeliveryLocation.device(coordinate, accuracyMeters: fix.accuracyMeters)
        : !_coordinateEdited && prior?.coordinate == coordinate
            ? prior!
            : DeliveryLocation.manual(coordinate);
    Navigator.of(context).pop(ManualPinSelection.existingDelivery(pin, address: address));
  }

  String _status(LocationStatus status) => switch (status) {
    LocationStatus.idle => 'Enter coordinates or request your current location.',
    LocationStatus.checking || LocationStatus.requestingPermission ||
      LocationStatus.locating => 'Waiting for permission and a single location sample…',
    LocationStatus.ready => 'Location received. Review the coordinates, accuracy and address.',
    LocationStatus.denied || LocationStatus.permanentlyDenied => _location.usesBrowserPermission
      ? 'Location blocked. In Chrome, allow Location in site permissions and retry.'
      : 'Location blocked. Allow location in Android app settings and retry.',
    LocationStatus.serviceDisabled => 'Enable device location or enter coordinates manually.',
    LocationStatus.timeout => 'Location timed out. Retry or enter coordinates manually.',
    LocationStatus.invalidFix => 'The location was invalid or outdated. Retry or enter coordinates manually.',
    LocationStatus.unsupported => 'Device location is unavailable here. Enter coordinates manually.',
    LocationStatus.failure => 'Could not obtain a location. Retry or enter coordinates manually.',
    LocationStatus.cancelled => 'Location request stopped.',
    LocationStatus.sessionEnded => 'Your session has ended.',
  };

  Widget _coordinateField(TextEditingController controller, String label, String id, double limit) =>
    TextFormField(controller: controller, key: ValueKey(id),
      enabled: !_location.busy,
      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
      decoration: InputDecoration(labelText: label),
      onChanged: (_) => _edited(coordinate: true),
      validator: (raw) {
        final value = double.tryParse(raw?.trim() ?? '');
        return value == null || !value.isFinite || value.abs() > limit
          ? 'Enter a valid $label' : null;
      });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Private delivery pin')),
    body: SafeArea(child: ListenableBuilder(listenable: _location,
      builder: (context, _) {
        if (!_active) {
          return const Center(child: Text('Your session has ended. Sign in again.'));
        }
        final busy = _location.busy;
        final coordinate = _coordinate;
        return Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SingleChildScrollView(padding: const EdgeInsets.all(20),
            child: Form(key: _form, child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('No map provider is contacted. Review the pin and delivery address before confirming. Nothing is saved by this screen.'),
                const SizedBox(height: 12),
                LocationPinPreview(coordinate: coordinate, selectedTitle: 'Private delivery pin'),
                const SizedBox(height: 12),
                Text(_status(_location.status), key: const ValueKey('private-status')),
                if (_deviceFix?.accuracyMeters != null)
                  Text('Estimated accuracy: ±${_deviceFix!.accuracyMeters!.toStringAsFixed(1)} m'),
                if (_message != null) Text(_message!),
                FilledButton.icon(key: const ValueKey('private-gps'),
                  onPressed: _location.canAcquire ? _acquire : null,
                  icon: const Icon(Icons.my_location), label: const Text('Use current location')),
                if (busy)
                  TextButton(onPressed: _location.cancel, child: const Text('Cancel location request')),
                if (_location.requiresRestart)
                  const Text('Close this screen before requesting another location.'),
                _coordinateField(_latitude, 'Latitude', 'private-latitude',
                  DeliveryCoordinate.mercatorLimit),
                const SizedBox(height: 8),
                _coordinateField(_longitude, 'Longitude', 'private-longitude', 180),
                const SizedBox(height: 8),
                TextFormField(key: const ValueKey('private-city'), controller: _city, enabled: !busy,
                  maxLength: DeliveryAddressDraft.maxCityLength,
                  decoration: const InputDecoration(labelText: 'City'),
                  onChanged: (_) => _edited(coordinate: false),
                  validator: (raw) => (raw ?? '').trim().isEmpty ? 'Enter city' : null),
                TextFormField(key: const ValueKey('private-street'), controller: _street, enabled: !busy,
                  maxLength: DeliveryAddressDraft.maxStreetLength, maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Street address'),
                  onChanged: (_) => _edited(coordinate: false),
                  validator: (raw) => (raw ?? '').trim().isEmpty ? 'Enter street address' : null),
                CheckboxListTile(key: const ValueKey('private-review'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('I reviewed this pin and delivery address.'),
                  value: _reviewed,
                  onChanged: busy || coordinate == null ? null :
                    (checked) => setState(() => _reviewed = checked ?? false)),
                FilledButton(key: const ValueKey('private-confirm'),
                  onPressed: busy || !_reviewed || coordinate == null ? null : _confirm,
                  child: const Text('Confirm delivery pin')),
                TextButton(onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel')),
              ],
            )),
          ),
        ));
      })),
  );
}

Future<ManualPinSelection?> pickPrivateDeliveryPin(BuildContext context, {
  required LocationSession session, required DeviceLocationPlatform platform,
  DeliveryLocation? initial, DeliveryAddressDraft? address,
}) async {
  if (!session.isCurrent) return null;
  final result = await Navigator.of(context).push<ManualPinSelection>(MaterialPageRoute(
    builder: (_) => PrivateDeliveryPinScreen(session: session, platform: platform,
      initial: initial, address: address)));
  return session.isCurrent && result?.isClassroom == false ? result : null;
}
