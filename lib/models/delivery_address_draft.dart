/// User-reviewable text only. No provider response, UID or raw metadata.
class DeliveryAddressDraft {
  const DeliveryAddressDraft._(this.city, this.street);
  static const maxCityLength = 120;
  static const maxStreetLength = 500;

  final String city;
  final String street;

  static DeliveryAddressDraft? tryCreate(String city, String street) {
    final c = city.trim();
    final s = street.trim();
    if (c.length > maxCityLength || s.length > maxStreetLength ||
        (c.isEmpty && s.isEmpty)) {
      return null;
    }
    return DeliveryAddressDraft._(c, s);
  }

  bool get isComplete => city.isNotEmpty && street.isNotEmpty;

  @override
  bool operator ==(Object other) => other is DeliveryAddressDraft &&
      city == other.city && street == other.street;
  @override
  int get hashCode => Object.hash(city, street);
}
