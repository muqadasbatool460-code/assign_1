import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/delivery_address_draft.dart';
import '../models/delivery_location.dart';
import '../services/address_geocoder.dart';
import '../services/address_lookup_controller.dart';
import '../services/device_location_platform.dart';

/// Non-null route result also supports deliberately clearing all address text.
class AddressReviewResult {
  const AddressReviewResult(this.address);
  final DeliveryAddressDraft? address;
}

/// Explicit address assistance for one candidate. Native results are suggestions
/// only; the caller receives manually reviewed text or null on cancellation.
class DeliveryAddressReviewScreen extends StatefulWidget {
  const DeliveryAddressReviewScreen({super.key, required this.coordinate,
    required this.session, this.initial, this.geocoder,
    this.debounce = const Duration(milliseconds: 300),
    this.timeout = const Duration(seconds: 8),
    this.minimumInterval = const Duration(seconds: 2)});
  final DeliveryCoordinate coordinate;
  final LocationSession session;
  final DeliveryAddressDraft? initial;
  final AddressGeocoder? geocoder;
  final Duration debounce, timeout, minimumInterval;

  @override
  State<DeliveryAddressReviewScreen> createState() => _DeliveryAddressReviewScreenState();
}

class _DeliveryAddressReviewScreenState extends State<DeliveryAddressReviewScreen>
    with WidgetsBindingObserver {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _city, _street;
  late final AddressLookupController _lookup;
  late final StreamSubscription<bool> _sessionChanges;
  bool _ended = false, _foreground = true, _closing = false;
  bool get _active => !_ended && !_closing && widget.session.isCurrent;
  bool get _allowed => _active && _foreground;

  @override
  void initState() {
    super.initState();
    _ended = !widget.session.isCurrent;
    _city = TextEditingController(text: _ended ? '' : widget.initial?.city ?? '');
    _street = TextEditingController(text: _ended ? '' : widget.initial?.street ?? '');
    _foreground = WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _lookup = AddressLookupController(geocoder: widget.geocoder, allowed: () => _allowed,
      debounce: widget.debounce, timeout: widget.timeout, minimumInterval: widget.minimumInterval);
    _lookup.setCandidate(widget.coordinate);
    _sessionChanges = widget.session.changes.listen((valid) {
      if (!valid) _endSession();
    }, onError: (Object _) => _endSession());
    WidgetsBinding.instance.addObserver(this);
  }

  void _endSession() {
    if (!mounted || _ended) return;
    setState(() => _ended = true);
    _city.clear();
    _street.clear();
    _lookup.cancel();
  }

  @override
  void didUpdateWidget(covariant DeliveryAddressReviewScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session) ||
        oldWidget.coordinate != widget.coordinate ||
        !identical(oldWidget.geocoder, widget.geocoder)) {
      _endSession();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    setState(() => _foreground = state == AppLifecycleState.resumed);
    if (!_foreground) _lookup.cancel();
  }

  void _apply(DeliveryAddressDraft suggestion) {
    if (!_allowed || !_lookup.suggestions.contains(suggestion)) return;
    // Explicit choice replaces only the available suggested fields.
    if (suggestion.city.isNotEmpty) _city.text = suggestion.city;
    if (suggestion.street.isNotEmpty) _street.text = suggestion.street;
    _lookup.cancel();
  }

  void _confirm() {
    if (!_allowed || !_form.currentState!.validate()) return;
    _closing = true;
    _lookup.cancel();
    final address = DeliveryAddressDraft.tryCreate(_city.text, _street.text);
    Navigator.of(context).pop(AddressReviewResult(address));
  }

  @override
  void dispose() {
    _closing = true;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_sessionChanges.cancel().catchError((Object _) {}));
    _lookup.dispose();
    _city.dispose();
    _street.dispose();
    super.dispose();
  }

  String _status(AddressLookupStatus status) => switch (status) {
    AddressLookupStatus.idle => '',
    AddressLookupStatus.loading => 'Looking up address…',
    AddressLookupStatus.ready => 'Review the suggestion before using it.',
    AddressLookupStatus.ambiguous => 'Multiple possible addresses. Choose one or type your own.',
    AddressLookupStatus.empty => 'No address was found. Enter it manually.',
    AddressLookupStatus.timeout => 'Lookup timed out. Enter the address manually or retry when available.',
    AddressLookupStatus.unavailable => 'Native address lookup is unavailable.',
    AddressLookupStatus.rateLimited => 'Address service is busy, rate-limited or offline. Wait and retry or enter text.',
    AddressLookupStatus.offline => 'Address service is offline or unavailable. Enter text manually.',
    AddressLookupStatus.failure => 'Could not look up the address. Enter it manually.',
  };

  @override
  Widget build(BuildContext context) => PopScope<AddressReviewResult>(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) { _closing = true; _lookup.cancel(); }
    },
    child: Scaffold(appBar: AppBar(title: const Text('Review delivery address')),
      body: SafeArea(child: ListenableBuilder(listenable: _lookup, builder: (context, _) {
        if (!_active) {
          return const Center(child: Padding(padding: EdgeInsets.all(24),
            child: Text('Your session has ended. Sign in again.')));
        }
        final theme = Theme.of(context);
        return Center(child: SingleChildScrollView(padding: const EdgeInsets.all(20),
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560),
            child: Form(key: _form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min, children: [
                const Text('Review or type the city and street for this pin. Include house, apartment or landmark details yourself.'),
                const SizedBox(height: 16),
                TextFormField(key: const ValueKey('address-city'), controller: _city,
                  enabled: _allowed, maxLength: DeliveryAddressDraft.maxCityLength,
                  decoration: const InputDecoration(labelText: 'City', border: OutlineInputBorder()),
                  validator: (value) => (value?.trim().length ?? 0) > DeliveryAddressDraft.maxCityLength
                    ? 'City is too long' : null),
                TextFormField(key: const ValueKey('address-street'), controller: _street,
                  enabled: _allowed, maxLength: DeliveryAddressDraft.maxStreetLength,
                  minLines: 2, maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Street address', border: OutlineInputBorder()),
                  validator: (value) => (value?.trim().length ?? 0) > DeliveryAddressDraft.maxStreetLength
                    ? 'Address is too long' : null),
                if (_lookup.configured) ...[
                  const Text('Optional lookup sends only this pin’s coordinates to your device’s native address service. Results may be inaccurate.'),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(key: const ValueKey('address-lookup'),
                    onPressed: _lookup.canLookup ? _lookup.lookup : null,
                    icon: const Icon(Icons.location_searching), label: const Text('Suggest address')),
                ] else
                  const Text('Address suggestions are unavailable in this build or on this device. Manual entry still works.'),
                if (_lookup.status != AddressLookupStatus.idle)
                  Semantics(liveRegion: true, child: Text(_status(_lookup.status),
                    key: const ValueKey('address-status'))),
                if (_lookup.status == AddressLookupStatus.loading)
                  Row(children: [
                    const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                    TextButton(onPressed: _lookup.cancel, child: const Text('Cancel lookup')),
                  ])
                else if (_lookup.nativeBusy)
                  const Text('The previous native lookup is finishing. You can continue editing.'),
                for (final suggestion in _lookup.suggestions)
                  Card(color: theme.colorScheme.surfaceContainerHigh, child: Padding(
                    padding: const EdgeInsets.all(12), child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (suggestion.city.isNotEmpty) Text(suggestion.city, style: theme.textTheme.titleSmall),
                        if (suggestion.street.isNotEmpty) Text(suggestion.street),
                        TextButton(onPressed: _allowed ? () => _apply(suggestion) : null,
                          child: const Text('Use suggestion')),
                      ]))),
                const SizedBox(height: 16),
                FilledButton(key: const ValueKey('address-confirm'),
                  onPressed: _allowed ? _confirm : null, child: const Text('Use reviewed address')),
                TextButton(key: const ValueKey('address-cancel'),
                  onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
              ]))),
        ));
      })),
    ),
  );
}
