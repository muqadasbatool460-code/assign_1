import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/delivery_address_draft.dart';
import '../models/delivery_location.dart';
import 'address_geocoder.dart';

enum AddressLookupStatus { idle, loading, ready, ambiguous, empty, timeout,
  unavailable, rateLimited, offline, failure }

/// Explicit submit only. A generation binds results to the reviewed candidate;
/// no automatic lookup on movement, typing, resume or construction.
class AddressLookupController extends ChangeNotifier {
  AddressLookupController({required this.geocoder, required this.allowed,
    this.debounce = const Duration(milliseconds: 300),
    this.timeout = const Duration(seconds: 8),
    this.minimumInterval = const Duration(seconds: 2),
    DateTime Function()? now}) : _now = now ?? DateTime.now;

  final AddressGeocoder? geocoder;
  final bool Function() allowed;
  final Duration debounce, timeout, minimumInterval;
  final DateTime Function() _now;
  DeliveryCoordinate? _candidate;
  AddressLookupStatus _status = AddressLookupStatus.idle;
  List<DeliveryAddressDraft> _suggestions = const [];
  int _generation = 0;
  bool _disposed = false;
  bool _nativeBusy = false;
  DateTime? _lastStart;

  AddressLookupStatus get status => _status;
  List<DeliveryAddressDraft> get suggestions => allowed() ? _suggestions : const [];
  bool get configured => geocoder?.supported == true;
  bool get nativeBusy => _nativeBusy;
  bool get canLookup => !_disposed && configured && allowed() &&
      _candidate?.displayable == true && !_nativeBusy &&
      _status != AddressLookupStatus.loading;

  void _publish(AddressLookupStatus status, [List<DeliveryAddressDraft> values = const []]) {
    if (_disposed) return;
    _status = status;
    _suggestions = values;
    notifyListeners();
  }

  void setCandidate(DeliveryCoordinate? candidate) {
    if (_disposed) return;
    _generation++;
    _candidate = candidate;
    _publish(AddressLookupStatus.idle);
  }

  void cancel() {
    if (_disposed) return;
    _generation++;
    _publish(AddressLookupStatus.idle);
  }

  bool _active(int generation) => !_disposed && generation == _generation &&
      allowed() && _candidate?.displayable == true;

  Future<List<DeliveryAddressDraft>> _native(DeliveryCoordinate pin) async {
    _nativeBusy = true;
    try {
      return await geocoder!.reverse(pin);
    } finally {
      // Native geocoding Futures are not cancellable. Lock overlapping
      // submissions until actual completion, even after UI timeout/cancel.
      _nativeBusy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> lookup() async {
    if (!canLookup) return;
    final previous = _lastStart;
    if (previous != null && _now().difference(previous) < minimumInterval) {
      _publish(AddressLookupStatus.rateLimited);
      return;
    }
    final generation = ++_generation;
    final pin = _candidate!;
    _publish(AddressLookupStatus.loading);
    try {
      await Future<void>.delayed(debounce);
      if (!_active(generation)) return;
      _lastStart = _now();
      final values = await _native(pin).timeout(timeout);
      if (!_active(generation)) return;
      final unique = AddressSuggestionMapper.distinct(values);
      _publish(unique.isEmpty ? AddressLookupStatus.empty :
        unique.length == 1 ? AddressLookupStatus.ready : AddressLookupStatus.ambiguous, unique);
    } on TimeoutException {
      if (_active(generation)) _publish(AddressLookupStatus.timeout);
    } on AddressLookupException catch (error) {
      if (_active(generation)) {
        _publish(switch (error.kind) {
          AddressLookupError.unavailable => AddressLookupStatus.unavailable,
          AddressLookupError.rateLimited => AddressLookupStatus.rateLimited,
          AddressLookupError.offline => AddressLookupStatus.offline,
          AddressLookupError.failure => AddressLookupStatus.failure,
        });
      }
    } catch (_) {
      if (_active(generation)) _publish(AddressLookupStatus.failure);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _candidate = null;
    _suggestions = const [];
    super.dispose();
  }
}
