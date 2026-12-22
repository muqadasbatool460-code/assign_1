import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/user_profile.dart';
import '../models/delivery_address_draft.dart';
import '../models/delivery_location.dart';
import '../services/device_location_platform.dart';
import '../services/geolocator_device_location.dart';
import '../services/manual_pin_selection.dart';
import '../services/map_provider.dart';
import '../services/native_address_geocoder.dart';
import '../services/profile_service.dart';
import '../widgets/settings_section.dart';
import '../widgets/location_pin_preview.dart';
import 'manual_location_picker_screen.dart';
import 'private_delivery_pin_screen.dart';

typedef ProfileLocationPicker = Future<ManualPinSelection?> Function(
    BuildContext context, DeliveryLocation? initial, DeliveryAddressDraft? address);


/// Retained by the main host across tab switches and ordinary rotation.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.email, required this.repository,
    this.enabled = true, this.onLogout, this.locationSession,
    this.mapConfig, this.locationPicker});

  final String email;
  final ProfileRepository repository;
  final bool enabled;
  final Future<void> Function()? onLogout;
  final LocationSession? locationSession;
  final MapProviderConfig? mapConfig;
  /// Injectable route boundary for deterministic UI tests.
  final ProfileLocationPicker? locationPicker;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  int _generation = 0;
  bool _loading = true;
  bool _saving = false;
  bool _loadFailed = false;
  bool _saveFailed = false;
  String? _message;
  DeliveryLocation? _pin;
  bool _pinChanged = false;
  bool _unusablePin = false;
  bool _picking = false;
  bool _sessionEnded = false;
  String? _locationMessage;
  StreamSubscription<bool>? _sessionChanges;

  MapProviderConfig get _config => widget.mapConfig ?? MapProviderConfig.fromEnvironment();
  bool get _active => !_sessionEnded && (widget.locationSession?.isCurrent ?? true);
  bool get _editable => _active && widget.enabled && !_loading &&
      !_loadFailed && !_saving && !_picking;
  bool get _canPick => _editable && widget.locationSession != null &&
      _config.available && !_config.isDemo;

  @override
  void initState() {
    super.initState();
    _bindSession();
    if (_active) _load();
  }

  void _bindSession() {
    final session = widget.locationSession;
    _sessionEnded = session != null && !session.isCurrent;
    _sessionChanges = session?.changes.listen((valid) {
      if (!valid && identical(session, widget.locationSession)) _endSession();
    }, onError: (Object _) {
      if (identical(session, widget.locationSession)) _endSession();
    });
  }

  void _unbindSession() {
    final changes = _sessionChanges;
    _sessionChanges = null;
    if (changes != null) unawaited(changes.cancel().catchError((Object _) {}));
  }

  void _endSession() {
    if (!mounted || _sessionEnded) return;
    _generation++;
    setState(() {
      _sessionEnded = true;
      _fill(UserProfile.fromMap(const {}));
      _picking = false;
      _saving = false;
      _message = null;
    });
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        !identical(oldWidget.locationSession, widget.locationSession) ||
        oldWidget.email != widget.email) {
      _generation++;
      _unbindSession();
      _fill(UserProfile.fromMap(const {}));
      _picking = false;
      _bindSession();
      if (_active) _load();
    }
  }

  void _fill(UserProfile profile) {
    _name.text = profile.name;
    _phone.text = profile.phone;
    _city.text = profile.city;
    _address.text = profile.address;
    _pin = profile.deliveryLocation;
    _unusablePin = profile.hasUnusableDeliveryLocation;
    _pinChanged = false;
    _locationMessage = null;
  }

  Future<void> _load() async {
    if (!_active) return;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _saving = false;
      _loadFailed = false;
      _saveFailed = false;
      _message = null;
    });
    try {
      final profile = await widget.repository.loadProfile();
      if (!mounted || generation != _generation || !_active) return;
      _fill(profile);
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted || generation != _generation || !_active) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _save() async {
    if (!_editable || !(_form.currentState?.validate() ?? false)) {
      return;
    }
    final generation = _generation;
    final profile = UserProfile(name: _name.text, phone: _phone.text,
      city: _city.text, address: _address.text, deliveryLocation: _pin);
    if (!profile.isValid) {
      setState(() => _locationMessage = 'Review the delivery address and pin before saving.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _saveFailed = false;
      _message = null;
    });
    try {
      await widget.repository.saveProfile(profile);
      if (!mounted || generation != _generation || !_active) return;
      _fill(profile);
      setState(() {
        _saving = false;
        _message = 'Profile saved';
      });
    } catch (_) {
      if (!mounted || generation != _generation || !_active) return;
      setState(() {
        _saving = false;
        _saveFailed = true;
        _message = 'Could not save, try again';
      });
    }
  }

  Future<void> _openLocation({bool withoutMap = false}) async {
    if (withoutMap ? !_editable || widget.locationSession == null : !_canPick) return;
    final generation = _generation;
    final session = widget.locationSession!;
    final config = _config;
    final initial = _pin;
    final address = DeliveryAddressDraft.tryCreate(_city.text, _address.text);
    final picker = widget.locationPicker;
    FocusScope.of(context).unfocus();
    setState(() => _picking = true);
    try {
      final result = withoutMap
        ? await pickPrivateDeliveryPin(context, session: session,
            platform: const GeolocatorDeviceLocation(), initial: initial, address: address)
        : picker != null
        ? await picker(context, initial, address)
        : await pickDeliverySelection(context, config: config, initial: initial,
            initialAddress: address, session: session,
            platform: const GeolocatorDeviceLocation(),
            geocoder: const NativeAddressGeocoder(
              approved: bool.fromEnvironment('SHOPEASE_GEOCODER_APPROVED')),
            requireReviewedAddress: true);
      if (!mounted || generation != _generation || !_active ||
          !widget.enabled || !identical(session, widget.locationSession) ||
          (!withoutMap && (!_config.available || _config.isDemo || _config.tileUrl != config.tileUrl))) {
        return;
      }
      if (result == null) return; // Cancel never changes the form or saved pin.
      final pin = result.deliveryLocation;
      final reviewed = result.address;
      if (result.isClassroom || pin == null || reviewed == null || !reviewed.isComplete) {
        setState(() => _locationMessage = 'Review both address fields and confirm a delivery pin.');
        return;
      }
      setState(() {
        _city.text = reviewed.city;
        _address.text = reviewed.street;
        _pin = pin;
        _unusablePin = false;
        _pinChanged = true;
        _message = null;
        _locationMessage = 'Location selected. Save profile to keep it.';
      });
    } catch (_) {
      if (mounted && generation == _generation && _active && widget.enabled) {
        setState(() => _locationMessage = 'Could not open location picker. Try again.');
      }
    } finally {
      if (mounted && generation == _generation && _active) {
        setState(() => _picking = false);
      }
    }
  }

  void _removePin() {
    if (!_editable) return;
    setState(() {
      _pin = null;
      _unusablePin = false;
      _pinChanged = true;
      _message = null;
      _locationMessage = 'Pin removed from draft. Save profile to keep this change.';
    });
  }

  void _onFieldChanged(String id) {
    // Any direct user edit to city/street invalidates the pin immediately;
    // even undoing the text edit does not silently restore the former pin.
    if ((id == 'profile-city' || id == 'profile-address') && _pin != null) {
      setState(() {
        _pin = null;
        _pinChanged = true;
        _message = null;
        _locationMessage = 'Address changed. Select the pin again or save a text-only address.';
      });
    } else if (_message != null) {
      setState(() => _message = null);
    }
  }

  @override
  void dispose() {
    _generation++;
    _unbindSession();
    _pin = null;
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    _address.dispose();
    super.dispose();
  }

  Widget _field(String id, String label, TextEditingController controller,
      String? Function(String?) validator, {required IconData icon,
      TextInputType? keyboardType, int maxLines = 1}) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey(id), controller: controller,
      enabled: _editable,
      keyboardType: keyboardType, maxLines: maxLines,
      textCapitalization: keyboardType == TextInputType.phone
          ? TextCapitalization.none : TextCapitalization.words,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon),
        border: const OutlineInputBorder()),
      validator: validator,
      onChanged: (_) => _onFieldChanged(id),
    ),
  );

  Widget _deliveryLocationSection(BuildContext context) {
    final config = _config;
    final pin = _pin;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Delivery location', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            const Text('Optional. Keep a map pin with your delivery address. Nothing is saved until you save your profile.'),
            const SizedBox(height: 10),
            LocationPinPreview(coordinate: pin?.coordinate,
              selectedTitle: _pinChanged ? 'Selected delivery pin' : 'Saved delivery pin'),
            if (pin?.source == 'device') ...[
              const SizedBox(height: 6),
              Text(pin!.accuracyMeters == null ? 'Device estimate: accuracy unknown'
                : 'Device estimate: ±${pin.accuracyMeters!.toStringAsFixed(1)} m'),
            ],
            if (_unusablePin) ...[
              const SizedBox(height: 8),
              const Text('A saved pin does not match this address or is unavailable. It will be removed when you save unless you select a new pin.',
                key: ValueKey('profile-stale-pin')),
            ],
            if (!config.available || config.isDemo) ...[
              const SizedBox(height: 8),
              Text(config.isDemo
                ? 'Classroom maps are for practice only. Use the private pin option below or enter your street address.'
                : 'Live delivery maps are not configured. Use a private pin or save a text-only address.',
                key: const ValueKey('profile-map-unavailable')),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(key: const ValueKey('profile-select-location'),
              onPressed: _canPick ? _openLocation : null,
              icon: const Icon(Icons.map_outlined),
              label: Text(pin == null ? 'Select on map or use GPS' : 'Edit delivery pin')),
            if ((!config.available || config.isDemo) && widget.locationSession != null)
              OutlinedButton.icon(key: const ValueKey('profile-private-location'),
                onPressed: _editable && widget.locationSession != null
                    ? () => _openLocation(withoutMap: true) : null,
                icon: const Icon(Icons.my_location), label: const Text('Use private delivery pin')),
            if (pin != null || _unusablePin)
              TextButton.icon(key: const ValueKey('profile-remove-location'),
                onPressed: _editable ? _removePin : null,
                icon: const Icon(Icons.location_off_outlined),
                label: const Text('Remove pin')),
            if (_locationMessage != null)
              Semantics(liveRegion: true, child: Text(_locationMessage!,
                key: const ValueKey('profile-location-message'))),
          ])),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_active) return const Center(child: Text('Your session has ended. Sign in again.'));
    final theme = Theme.of(context);
    return Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: SingleChildScrollView(
        key: const ValueKey('profile-scroll'),
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CircleAvatar(radius: 32, backgroundColor: theme.colorScheme.primary,
            foregroundColor: theme.colorScheme.onPrimary,
            child: const Icon(Icons.person_outline, size: 36)),
          const SizedBox(height: 12),
          Text('Profile', textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          SelectableText(widget.email, key: const ValueKey('profile-email'),
            textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 24),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_loadFailed) ...[
            const Text('Could not load your profile. Check your connection and try again.',
              textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: widget.enabled ? _load : null,
              child: const Text('Retry')),
          ] else ...[
            Form(key: _form, child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _field('profile-name', 'Full name', _name, UserProfile.validateName,
                icon: Icons.person_outline, keyboardType: TextInputType.name),
              _field('profile-phone', 'Phone (03xxxxxxxxx)', _phone,
                UserProfile.validatePhone, icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone),
              _field('profile-city', 'City', _city, UserProfile.validateCity,
                icon: Icons.location_city_outlined),
              _field('profile-address', 'Street address', _address,
                UserProfile.validateAddress, icon: Icons.home_outlined,
                keyboardType: TextInputType.streetAddress, maxLines: 2),
              _deliveryLocationSection(context),
              ElevatedButton(key: const ValueKey('profile-save'),
                onPressed: _editable ? _save : null,
                child: const Text('Save profile')),
              if (_saving) ...[
                const SizedBox(height: 12),
                const Center(child: CircularProgressIndicator()),
              ],
              if (_message != null) ...[
                const SizedBox(height: 12),
                Semantics(liveRegion: true, child: Text(_message!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _saveFailed ? theme.colorScheme.error
                    : theme.colorScheme.primary))),
              ],
            ])),
          ],
          if (widget.onLogout != null)
            SettingsSection(enabled: widget.enabled, onLogout: widget.onLogout!,
              locationSession: widget.locationSession),
        ]),
      ),
    ));
  }
}
