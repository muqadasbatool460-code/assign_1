import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/delivery_location.dart';
import 'package:shopease/models/user_profile.dart';

DeliveryCoordinate coordinate(double lat, double lng) =>
    DeliveryCoordinate.tryCreate(lat, lng)!;
final manual = DeliveryLocation.manual(coordinate(30, 70));
final device = DeliveryLocation.device(coordinate(31, 73), accuracyMeters: 25);
UserProfile profile({DeliveryLocation? pin, String city = 'Demo City',
  String address = 'Demo street'}) => UserProfile(
    name: 'Demo User', phone: '03001234567', city: city, address: address,
    deliveryLocation: pin);

void main() {
  test('legacy no-pin profile remains valid and omits optional field', () {
    final restored = UserProfile.fromMap(profile(city: '', address: '').toMap());
    expect(restored.isValid, isTrue);
    expect(restored.deliveryLocation, isNull);
    expect(restored.hasUnusableDeliveryLocation, isFalse);
    expect(restored.toMap().containsKey('deliveryLocation'), isFalse);
  });
  test('manual pin round-trips exact trimmed address binding', () {
    final p = profile(pin: manual, city: ' Demo City ', address: ' Demo street ');
    final data = p.toMap();
    expect(data['deliveryLocation'], {
      'latitude': 30.0, 'longitude': 70.0, 'source': 'manualPin',
      'addressBinding': {'city': 'Demo City', 'address': 'Demo street'},
    });
    expect(UserProfile.fromMap(data).deliveryLocation, manual);
    expect(data.containsKey('email'), isFalse);
    expect(data.containsKey('createdAt'), isFalse);
  });
  test('device accuracy survives round trip and manual replacement omits it', () {
    final saved = profile(pin: device).toMap();
    expect(UserProfile.fromMap(saved).deliveryLocation, device);
    expect(saved['deliveryLocation']['accuracyMeters'], 25);
    expect(profile(pin: manual).toMap()['deliveryLocation'].containsKey('accuracyMeters'), isFalse);
  });
  test('explicit text-only profile payload never writes null location', () {
    expect(profile().toMap().containsKey('deliveryLocation'), isFalse);
  });
  test('both bounded address fields required when saving pin', () {
    for (final p in [
      profile(pin: manual, address: ' '),
      profile(pin: manual, city: ''),
      profile(pin: manual, city: List.filled(121, 'x').join()),
      profile(pin: manual, address: List.filled(501, 'x').join()),
    ]) {
      expect(p.isValid, isFalse);
      expect(p.toMap, throwsFormatException);
    }
  });
  test('legacy city or street edits hide old pin without altering text', () {
    for (final key in ['city', 'address']) {
      final data = profile(pin: manual).toMap()..[key] = 'Changed text';
      final restored = UserProfile.fromMap(data);
      expect(restored.deliveryLocation, isNull);
      expect(restored.hasUnusableDeliveryLocation, isTrue);
      expect(restored.toMap()[key], 'Changed text');
      expect(restored.toMap().containsKey('deliveryLocation'), isFalse);
    }
  });
  test('stored binding must match exact trimmed persisted strings', () {
    final data = profile(pin: manual).toMap()..['city'] = ' Demo City ';
    final restored = UserProfile.fromMap(data);
    expect(restored.city, 'Demo City');
    expect(restored.deliveryLocation, isNull);
  });
  test('missing malformed or unknown binding keys are ignored', () {
    for (final bound in [null, true, {}, {'city': 'Demo City'},
      {'city': 'Demo City', 'address': 'Demo street', 'uid': 'other'},
      {'city': 'Other city', 'address': 'Demo street'}]) {
      final data = profile(pin: manual).toMap();
      data['deliveryLocation'] = Map<String, dynamic>.from(data['deliveryLocation'] as Map)
        ..['addressBinding'] = bound;
      final recovered = UserProfile.fromMap(data);
      expect(recovered.deliveryLocation, isNull);
      expect(recovered.hasUnusableDeliveryLocation, isTrue);
    }
  });
  test('malformed optional field or core values never discard valid profile', () {
    for (final raw in [null, false, 'bad', <String, dynamic>{},
      {...manual.toMap(), 'addressBinding': {'city': 'Demo City','address': 'Demo street'}, 'latitude': double.nan},
      {...manual.toMap(), 'addressBinding': {'city': 'Demo City','address': 'Demo street'}, 'longitude': 181},
      {...manual.toMap(), 'addressBinding': {'city': 'Demo City','address': 'Demo street'}, 'accuracyMeters': 10},
      {...manual.toMap(), 'addressBinding': {'city': 'Demo City','address': 'Demo street'}, 'raw': 'no'}]) {
      final recovered = UserProfile.fromMap(profile().toMap()..['deliveryLocation'] = raw);
      expect(recovered.name, 'Demo User');
      expect(recovered.isValid, isTrue);
      expect(recovered.deliveryLocation, isNull);
      expect(recovered.hasUnusableDeliveryLocation, isTrue);
    }
  });
  test('read and serialize defensively without mutating supplied nested data', () {
    final data = profile(pin: device).toMap();
    final recovered = UserProfile.fromMap(data);
    final saved = recovered.toMap();
    saved['deliveryLocation']['addressBinding']['address'] = 'Changed';
    expect(data['deliveryLocation']['addressBinding']['address'], 'Demo street');
    expect(recovered.toMap()['deliveryLocation']['addressBinding']['address'], 'Demo street');
    expect(data['deliveryLocation']['accuracyMeters'], 25);
  });
  test('zero coordinates remain valid when explicitly bound; poles are not renderable', () {
    final zero = DeliveryLocation.manual(coordinate(0, 0));
    final restored = UserProfile.fromMap(profile(pin: zero).toMap());
    expect(restored.deliveryLocation, zero);
    final data = profile(pin: zero).toMap();
    data['deliveryLocation']['latitude'] = 90;
    expect(UserProfile.fromMap(data).deliveryLocation, isNull);
  });
}
