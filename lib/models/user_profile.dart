/// Editable fields only. Authentication owns email; registration owns createdAt.
class UserProfile {
  UserProfile({required String name, required String phone,
    required String city, required String address})
      : name = name.trim(), phone = phone.trim(), city = city.trim(),
        address = address.trim();

  final String name, phone, city, address;

  factory UserProfile.fromMap(Map<String, dynamic> data) {
    String field(String key) => data[key] is String ? data[key] as String : '';
    return UserProfile(name: field('name'), phone: field('phone'),
      city: field('city'), address: field('address'));
  }

  static String? validateName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Enter your name';
    return _length(name, 120);
  }

  static String? validatePhone(String? value) =>
      RegExp(r'^03[0-9]{9}$').hasMatch(value?.trim() ?? '')
          ? null : 'Enter 11 digits starting with 03';

  // The assignment permits blank city/address; checkout requires both.
  static String? validateCity(String? value) => _length(value, 120);
  static String? validateAddress(String? value) => _length(value, 500);
  static String? _length(String? value, int max) =>
      (value?.trim().length ?? 0) > max ? 'Use at most $max characters' : null;

  bool get isValid => validateName(name) == null && validatePhone(phone) == null &&
      validateCity(city) == null && validateAddress(address) == null;

  Map<String, dynamic> toMap() => {
    'name': name, 'phone': phone, 'city': city, 'address': address,
  };
}
