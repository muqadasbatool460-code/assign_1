import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import '../models/delivery_address_draft.dart';
import '../models/delivery_location.dart';
import 'address_geocoder.dart';

/// Optional Android native geocoder. Enable only after operator approval.
/// No public geocoder, search API or automatic coordinate submission.
class NativeAddressGeocoder implements AddressGeocoder {
  const NativeAddressGeocoder({required this.approved});
  final bool approved;
  static bool _inFlight = false;

  @override
  bool get supported => approved && !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<List<DeliveryAddressDraft>> reverse(DeliveryCoordinate coordinate) async {
    if (!supported || !coordinate.displayable) {
      throw const AddressLookupException(AddressLookupError.unavailable);
    }
    if (_inFlight) throw const AddressLookupException(AddressLookupError.rateLimited);
    _inFlight = true;
    try {
      // v5 instance API; device locale is the default.
      final placemarks = await Geocoding().placemarkFromCoordinates(
        coordinate.latitude, coordinate.longitude);
      final results = <DeliveryAddressDraft>[];
      for (final mark in placemarks) {
        final mapped = AddressSuggestionMapper.fromFields(locality: mark.locality,
          subLocality: mark.subLocality, thoroughfare: mark.thoroughfare,
          subThoroughfare: mark.subThoroughfare, street: mark.street);
        if (mapped != null) results.add(mapped);
      }
      return AddressSuggestionMapper.distinct(results);
    } on MissingPluginException {
      throw const AddressLookupException(AddressLookupError.unavailable);
    } on PlatformException catch (error) {
      // Native IO_ERROR may be offline, transient, or quota/rate limitation.
      // Do not infer an exact cause or expose raw provider descriptions.
      if (error.code == 'IO_ERROR' || error.code == 'RATE_LIMIT_EXCEEDED') {
        throw const AddressLookupException(AddressLookupError.rateLimited);
      }
      if (error.code == 'NOT_AVAILABLE' || error.code == 'NETWORK_ERROR') {
        throw const AddressLookupException(AddressLookupError.offline);
      }
      if (error.code == 'NOT_FOUND' || error.code == 'NO_RESULT') return [];
      throw const AddressLookupException(AddressLookupError.failure);
    } on UnsupportedError {
      throw const AddressLookupException(AddressLookupError.unavailable);
    } catch (_) {
      throw const AddressLookupException(AddressLookupError.failure);
    } finally {
      _inFlight = false;
    }
  }
}
