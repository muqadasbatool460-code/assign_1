import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/user_profile.dart';

void main() {
  test('existing signup document loads with blank new fields', () {
    final p = UserProfile.fromMap({'name': 'Ayesha', 'email': 'old@example.com', 'createdAt': 123});
    expect(p.name, 'Ayesha');
    expect([p.phone, p.city, p.address], ['', '', '']);
  });
  test('missing or malformed fields are safely empty', () {
    final p = UserProfile.fromMap({'name': 123, 'phone': null, 'city': [], 'address': true});
    expect(p.toMap(), {'name': '', 'phone': '', 'city': '', 'address': ''});
  });
  test('trimmed merge payload contains only editable fields', () {
    final p = UserProfile(name: ' Ayesha ', phone: ' 03001234567 ', city: ' Lahore ', address: ' Street 4 ');
    expect(p.toMap(), {'name': 'Ayesha', 'phone': '03001234567', 'city': 'Lahore', 'address': 'Street 4'});
    expect(p.isValid, isTrue);
  });
  test('name cannot be empty or whitespace', () {
    expect(UserProfile.validateName('  '), isNotNull);
    expect(UserProfile.validateName('Ayesha'), isNull);
  });
  test('phone must have exactly eleven ASCII digits starting with 03', () {
    for (final invalid in ['', '0300123456', '030012345678', '04001234567', '+923001234567', '03abcdefgh9', '03 001234567']) {
      expect(UserProfile.validatePhone(invalid), isNotNull, reason: invalid);
    }
    expect(UserProfile.validatePhone('03001234567'), isNull);
  });
  test('optional city and address can be blank but are bounded', () {
    final p = UserProfile(name: 'Ayesha', phone: '03001234567', city: '', address: '');
    expect(p.isValid, isTrue);
    expect(UserProfile.validateCity(List.filled(121, 'a').join()), isNotNull);
    expect(UserProfile.validateAddress(List.filled(501, 'a').join()), isNotNull);
    expect(UserProfile.validateName(List.filled(121, 'a').join()), isNotNull);
  });
}
