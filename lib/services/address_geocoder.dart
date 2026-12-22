import '../models/delivery_address_draft.dart';
import '../models/delivery_location.dart';

enum AddressLookupError { unavailable, rateLimited, offline, failure }

class AddressLookupException implements Exception {
  const AddressLookupException(this.kind);
  final AddressLookupError kind;
}

abstract class AddressGeocoder {
  bool get supported;
  Future<List<DeliveryAddressDraft>> reverse(DeliveryCoordinate coordinate);
}

/// Only meaningful, bounded provider fields; never invent a number or street.
/// Keep distinct results for user review, not automatic closest-result choice.
class AddressSuggestionMapper {
  static String clean(String? text, int maxLength) {
    final value = (text ?? '').replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ').trim();
    return value.length <= maxLength ? value : '';
  }

  static DeliveryAddressDraft? fromFields({String? locality, String? subLocality,
    String? thoroughfare, String? subThoroughfare, String? street}) {
    final city = clean(locality, DeliveryAddressDraft.maxCityLength);
    final road = clean(thoroughfare, DeliveryAddressDraft.maxStreetLength);
    final number = clean(subThoroughfare, 80);
    final area = clean(subLocality, DeliveryAddressDraft.maxStreetLength);
    final rawStreet = clean(street, DeliveryAddressDraft.maxStreetLength);
    final parts = <String>[
      if (road.isNotEmpty) [if (number.isNotEmpty) number, road].join(' ')
      else if (rawStreet.isNotEmpty && rawStreet.toLowerCase() != city.toLowerCase()) rawStreet,
      if (area.isNotEmpty && area.toLowerCase() != city.toLowerCase()) area,
    ];
    final unique = <String>[];
    for (final part in parts) {
      if (!unique.any((old) => old.toLowerCase() == part.toLowerCase())) unique.add(part);
    }
    final line = clean(unique.join(', '), DeliveryAddressDraft.maxStreetLength);
    return DeliveryAddressDraft.tryCreate(city, line);
  }

  static List<DeliveryAddressDraft> distinct(Iterable<DeliveryAddressDraft> values) {
    final keys = <String>{};
    final result = <DeliveryAddressDraft>[];
    for (final value in values) {
      if (keys.add('${value.city.toLowerCase()}\u0000${value.street.toLowerCase()}')) {
        result.add(value);
        if (result.length == 5) break;
      }
    }
    return List.unmodifiable(result);
  }
}
