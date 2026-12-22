import 'delivery_location.dart';

/// Persistence adapter for the Phase 10 profile-only addressBinding contract.
/// Core DeliveryLocation stays renderer/provider/Firestore independent. An old
/// client can merge a text edit without knowing about this field; never reuse
/// its pin unless the full stored address still matches the original binding.
class ProfileLocationBinding {
  static bool validAddress(String city, String address) =>
      city.isNotEmpty && city == city.trim() && city.length <= 120 &&
      address.isNotEmpty && address == address.trim() && address.length <= 500;

  static DeliveryLocation? read(Map<String, dynamic> profile) {
    final raw = profile['deliveryLocation'];
    final city = profile['city'];
    final address = profile['address'];
    if (raw is! Map<String, dynamic> || city is! String ||
        address is! String || !validAddress(city, address)) {
      return null;
    }
    final bound = raw['addressBinding'];
    if (bound is! Map<String, dynamic> || bound.length != 2 ||
        bound['city'] != city || bound['address'] != address) {
      return null;
    }
    // Strict core parser rejects extra keys, invalid source, ranges and types.
    final core = Map<String, dynamic>.of(raw)..remove('addressBinding');
    return DeliveryLocation.tryFromMap(core);
  }

  static Map<String, Object> write(DeliveryLocation pin, String city, String address) {
    if (!validAddress(city, address)) {
      throw const FormatException('A pin requires a reviewed city and street address.');
    }
    return {
      ...pin.toMap(),
      'addressBinding': {'city': city, 'address': address},
    };
  }
}
