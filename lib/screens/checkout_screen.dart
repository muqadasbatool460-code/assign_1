import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/cart_item.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/delivery_address_draft.dart';
import '../models/delivery_location.dart';
import '../services/order_service.dart';
import '../services/profile_service.dart';
import '../services/device_location_platform.dart';
import '../services/geolocator_device_location.dart';
import '../services/manual_pin_selection.dart';
import '../services/map_provider.dart';
import '../services/native_address_geocoder.dart';
import '../widgets/location_pin_preview.dart';
import 'manual_location_picker_screen.dart';
import 'private_delivery_pin_screen.dart';

typedef CheckoutLocationPicker = Future<ManualPinSelection?> Function(
    BuildContext context, DeliveryLocation? initial, DeliveryAddressDraft? address);

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, required this.cart, required this.repository, this.profileRepository,
    this.locationSession, this.mapConfig, this.locationPicker});
  final CartContents cart;
  final OrderRepository repository;
  final ProfileRepository? profileRepository;
  final LocationSession? locationSession;
  final MapProviderConfig? mapConfig;
  final CheckoutLocationPicker? locationPicker;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  OrderDraft? _attempt;
  String? _attemptId;
  bool _busy = false;
  bool _stale = false;
  String? _error;
  bool _loadingProfile = false;
  bool _profileFailed = false;
  final _editedFields = <String>{};
  int _profileGeneration = 0;
  int _scopeGeneration = 0;
  StreamSubscription<bool>? _sessionChanges;
  bool _ended = false;
  bool _picking = false;
  bool _completed = false;
  bool _pinTouched = false;
  bool _pinFromProfile = false;
  DeliveryLocation? _pin;
  DeliveryAddressDraft? _pinAddress;
  String? _locationMessage;

  bool get _active => !_ended && (widget.locationSession?.isCurrent ?? true);
  bool get _editable => _active && !_busy && !_picking && !_completed && _attempt == null;
  MapProviderConfig get _config => widget.mapConfig ?? MapProviderConfig.fromEnvironment();
  bool get _canPick => _editable && widget.locationSession != null &&
      _config.available && !_config.isDemo;
  DeliveryLocation? get _boundPin => _pinAddress?.city == _city.text.trim() &&
      _pinAddress?.street == _address.text.trim() ? _pin : null;

  @override
  void initState() {
    super.initState();
    final session = widget.locationSession;
    _ended = session != null && !session.isCurrent;
    _sessionChanges = session?.changes.listen((valid) {
      if (!valid) _endSession();
    }, onError: (Object _) => _endSession());
    if (_active) _loadSavedProfile();
  }

  @override
  void didUpdateWidget(covariant CheckoutScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A checkout is bound to its original repositories/cart/account. Never
    // transplant an outstanding attempt or a delivery draft to another owner.
    if (!identical(oldWidget.locationSession, widget.locationSession) ||
        !identical(oldWidget.repository, widget.repository) ||
        !identical(oldWidget.profileRepository, widget.profileRepository) ||
        !identical(oldWidget.cart, widget.cart)) {
      _endSession();
    }
  }

  void _dropPin() {
    _pin = null;
    _pinAddress = null;
    _pinFromProfile = false;
  }

  void _endSession() {
    if (!mounted || _ended) return;
    _scopeGeneration++;
    _profileGeneration++;
    setState(() {
      _ended = true;
      _busy = false;
      _picking = false;
      _loadingProfile = false;
      _profileFailed = false;
      _attempt = null;
      _attemptId = null;
      _dropPin();
      _name.clear();
      _phone.clear();
      _city.clear();
      _address.clear();
      _locationMessage = null;
      _error = null;
    });
  }

  Future<void> _loadSavedProfile() async {
    final repository = widget.profileRepository;
    if (repository == null || !_editable || _loadingProfile) return;
    final generation = ++_profileGeneration;
    setState(() { _loadingProfile = true; _profileFailed = false; });
    try {
      final profile = await repository.loadProfile();
      if (!mounted || generation != _profileGeneration || !_active) return;
      // Never overwrite manual input, even if the user typed then erased it.
      // Once an order attempt exists, its immutable delivery data is locked.
      if (_attempt == null && !_busy) {
        void fill(String key, TextEditingController controller, String value) {
          if (!_editedFields.contains(key) && controller.text.isEmpty) {
            controller.text = value;
          }
        }
        fill('checkout-name', _name, profile.name);
        fill('checkout-phone', _phone, profile.phone);
        fill('checkout-city', _city, profile.city);
        fill('checkout-address', _address, profile.address);
        // Both untouched address fields must match the saved reviewed binding.
        // Any address typing, picker opening/cancellation or text-only choice
        // permanently suppresses automatic pin insertion for this checkout.
        if (!_pinTouched && !_picking && !_editedFields.contains('checkout-city') &&
            !_editedFields.contains('checkout-address') && _pin == null &&
            _city.text == profile.city && _address.text == profile.address) {
          final address = DeliveryAddressDraft.tryCreate(profile.city, profile.address);
          if (!profile.hasUnusableDeliveryLocation && profile.deliveryLocation != null &&
              address?.isComplete == true) {
            _pin = profile.deliveryLocation;
            _pinAddress = address;
            _pinFromProfile = true;
          } else if (profile.hasUnusableDeliveryLocation) {
            _locationMessage = 'Saved pin is unavailable or does not match the address. Use text only or select a pin.';
          }
        }
      }
      setState(() => _loadingProfile = false);
    } catch (_) {
      if (!mounted || generation != _profileGeneration || !_active) return;
      setState(() { _loadingProfile = false; _profileFailed = true; });
    }
  }


  Future<void> _openLocation({bool withoutMap = false}) async {
    if ((withoutMap ? !_editable || widget.locationSession == null : !_canPick) ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final generation = _scopeGeneration;
    final session = widget.locationSession!;
    final config = _config;
    final initial = _boundPin;
    final address = DeliveryAddressDraft.tryCreate(_city.text, _address.text);
    FocusScope.of(context).unfocus();
    setState(() {
      _picking = true;
      _pinTouched = true;
      // A late profile response must not write address fields under the picker
      // or after cancellation; preserve the exact pre-picker text.
      _editedFields.addAll(['checkout-city', 'checkout-address']);
    });
    try {
      final picker = widget.locationPicker;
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
      if (!mounted || generation != _scopeGeneration || !_active ||
          _attempt != null || _busy || !identical(session, widget.locationSession) ||
          (!withoutMap && (!_config.available || _config.isDemo || _config.tileUrl != config.tileUrl)) ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      if (result == null) return;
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
        _pinAddress = reviewed;
        _pinFromProfile = false;
        _locationMessage = 'Location selected for this order only.';
      });
    } catch (_) {
      if (mounted && generation == _scopeGeneration && _active) {
        setState(() => _locationMessage = 'Could not open location picker. Try again or use text only.');
      }
    } finally {
      if (mounted && generation == _scopeGeneration && _active) {
        setState(() => _picking = false);
      }
    }
  }

  void _useTextOnly() {
    if (!_editable) return;
    setState(() {
      _pinTouched = true;
      _dropPin();
      _locationMessage = 'This order will use the street address without a map pin.';
    });
  }

  void _fieldChanged(String key) {
    if (!_editable) return;
    _editedFields.add(key);
    if (key == 'checkout-city' || key == 'checkout-address') {
      setState(() {
        _pinTouched = true;
        if (_pin != null) {
          _dropPin();
          _locationMessage = 'Address changed. Select a new pin or continue without one.';
        } else {
          _locationMessage = null;
        }
      });
    }
  }

  @override
  void dispose() {
    _scopeGeneration++;
    _profileGeneration++;
    final changes = _sessionChanges;
    if (changes != null) unawaited(changes.cancel().catchError((Object _) {}));
    _dropPin();
    _attempt = null;
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _placeOrder() async {
    if (!_active || _busy || _picking || _completed || _stale || !widget.cart.canCheckout) return;
    if (_attempt == null) {
      if (!(_form.currentState?.validate() ?? false)) return;
      try {
        final draft = OrderDraft(cart: widget.cart, delivery: DeliveryDetails(
          name: _name.text, phone: _phone.text, city: _city.text, address: _address.text,
          deliveryLocation: _boundPin,
        ));
        _attemptId = widget.repository.newAttemptId();
        _attempt = draft;
        // Freeze this snapshot before any asynchronous commit or retry.
        _profileGeneration++;
        _loadingProfile = false;
        _profileFailed = false;
      } on FormatException catch (e) {
        setState(() => _error = e.message);
        return;
      } catch (_) {
        setState(() => _error = 'Could not start checkout. Check your session and try again.');
        return;
      }
    }
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = null; });
    final generation = _scopeGeneration;
    final OrderReceipt receipt;
    try {
      receipt = await widget.repository.placeOrder(_attemptId!, _attempt!);
    } on CartChangedException {
      if (!mounted || !_active || generation != _scopeGeneration) return;
      setState(() {
        _busy = false;
        _stale = true;
        _error = 'Your cart or product prices changed. Return to the cart and review the updated summary.';
      });
      return;
    } catch (_) {
      if (!mounted || !_active || generation != _scopeGeneration) return;
      setState(() {
        _busy = false;
        _error = 'Could not confirm your order. Retry to check the same order attempt, or return to your cart and refresh. Do not add items again until you check your cart.';
      });
      return;
    }
    if (!mounted || !_active || generation != _scopeGeneration) return;
    setState(() { _busy = false; _completed = true; });
    if (ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).pop(receipt);
  }

  Widget _field(String key, String label, TextEditingController controller,
      String? Function(String?) validator, {TextInputType? keyboardType,
      int maxLines = 1, Iterable<String>? autofillHints}) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      key: ValueKey(key), controller: controller,
      onChanged: (_) => _fieldChanged(key), enabled: _editable,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      keyboardType: keyboardType, maxLines: maxLines, validator: validator,
      autofillHints: autofillHints,
    ),
  );

  Widget _locationSection(BuildContext context) {
    final pin = _attempt == null ? _boundPin : _attempt!.delivery.deliveryLocation;
    final config = _config;
    return Padding(padding: const EdgeInsets.only(bottom: 16), child: Card(
      margin: EdgeInsets.zero,
      child: Padding(padding: const EdgeInsets.all(14), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Delivery location (optional)', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          const Text('Use a pin for this order, or continue with your street address. Your saved profile will not change.'),
          const SizedBox(height: 10),
          LocationPinPreview(coordinate: pin?.coordinate, selectedTitle:
            _attempt != null ? 'Order delivery pin' :
            _pinFromProfile ? 'Saved profile pin' : 'Selected delivery pin'),
          if (pin?.source == 'device') ...[
            const SizedBox(height: 6),
            Text(pin!.accuracyMeters == null ? 'Device estimate: accuracy unknown'
              : 'Device estimate: ±${pin.accuracyMeters!.toStringAsFixed(1)} m'),
          ],
          if (_attempt != null) ...[
            const SizedBox(height: 8),
            const Text('Delivery details are locked to this order attempt.',
              key: ValueKey('checkout-location-locked')),
          ] else ...[
            if (!config.available || config.isDemo)
              const Padding(padding: EdgeInsets.only(top: 8),
                child: Text('Live maps require an approved provider. You can still use a private pin or text-only checkout.')),
            const SizedBox(height: 8),
            OutlinedButton.icon(key: const ValueKey('checkout-select-location'),
              onPressed: _canPick ? _openLocation : null,
              icon: const Icon(Icons.map_outlined),
              label: Text(pin == null ? 'Select on map or use GPS' : 'Edit delivery pin')),
            if ((!config.available || config.isDemo) && widget.locationSession != null)
              OutlinedButton.icon(key: const ValueKey('checkout-private-location'),
                onPressed: _editable && widget.locationSession != null
                    ? () => _openLocation(withoutMap: true) : null,
                icon: const Icon(Icons.my_location), label: const Text('Use private delivery pin')),
            if (pin != null || !_pinTouched)
              TextButton.icon(key: const ValueKey('checkout-text-only'),
                onPressed: _editable ? _useTextOnly : null,
                icon: const Icon(Icons.location_off_outlined),
                label: const Text('Use address only')),
          ],
          if (_locationMessage != null && _attempt == null)
            Semantics(liveRegion: true, child: Text(_locationMessage!,
              key: const ValueKey('checkout-location-message'))),
        ],
      )),
    ));
  }

  @override
  Widget build(BuildContext context) => !_active
    ? Scaffold(appBar: AppBar(title: const Text('Checkout')),
        body: const Center(child: Text('Your session has ended. Sign in again.')))
    : PopScope(
    key: const ValueKey('checkout-pop-scope'),
    canPop: !_busy && !_picking,
    child: Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Form(key: _form, child: SingleChildScrollView(
          key: const ValueKey('checkout-scroll'),
          padding: const EdgeInsets.all(20), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Order summary', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          for (final item in widget.cart.items)
            Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.name, style: Theme.of(context).textTheme.titleMedium),
                Wrap(spacing: 16, runSpacing: 4, children: [
                  Text('Quantity: ${item.quantity ?? '—'}'),
                  Text(formatPkr(item.lineTotalPaisa), style: Theme.of(context).textTheme.titleSmall),
                ]),
              ],
            )),
          const Divider(),
          Text('Subtotal: ${formatPkr(widget.cart.subtotalPaisa)}',
            style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 24),
          Text('Delivery information', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 14),
          if (_loadingProfile && _attempt == null) ...[
            const LinearProgressIndicator(),
            const Text('Loading saved profile… You can enter details manually.'),
            const SizedBox(height: 12),
          ],
          if (_profileFailed && _attempt == null) ...[
            const Text('Could not load saved profile. Enter delivery details manually or retry.'),
            Align(alignment: Alignment.centerLeft, child: TextButton(
              onPressed: _editable ? _loadSavedProfile : null, child: const Text('Retry profile'))),
          ],
          _field('checkout-name', 'Full name', _name, DeliveryDetails.validateName,
            keyboardType: TextInputType.name, autofillHints: const [AutofillHints.name]),
          _field('checkout-phone', 'Phone (03xxxxxxxxx)', _phone, DeliveryDetails.validatePhone,
            keyboardType: TextInputType.phone, autofillHints: const [AutofillHints.telephoneNumber]),
          _field('checkout-city', 'City', _city, DeliveryDetails.validateCity,
            autofillHints: const [AutofillHints.addressCity]),
          _field('checkout-address', 'Street address', _address, DeliveryDetails.validateAddress,
            keyboardType: TextInputType.streetAddress, maxLines: 2,
            autofillHints: const [AutofillHints.fullStreetAddress]),
          _locationSection(context),
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(liveRegion: true, child: Text(_error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)))),
          if (_busy) const LinearProgressIndicator(),
          const SizedBox(height: 12),
          ElevatedButton(key: const ValueKey('place-order'),
            onPressed: _busy || _picking || _completed || _stale || !widget.cart.canCheckout ? null : _placeOrder,
            child: Text(_busy ? 'Placing order…' : _attempt == null ? 'Place order' : 'Retry order')),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _busy || _picking ? null : () => Navigator.of(context).pop(),
            child: const Text('Back to cart')),
        ]))),
      ))),
    ),
  );
}
