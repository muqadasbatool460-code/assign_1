import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/cart_item.dart';
import 'package:shopease/models/delivery_location.dart';
import 'package:shopease/models/order.dart';
import 'package:shopease/models/product.dart';
import 'package:shopease/models/user_profile.dart';
import 'order_test.dart' show item;
import 'manual_pin_selection_test.dart' show pin;

final manual = DeliveryLocation.manual(pin(30, 70));
final device = DeliveryLocation.device(pin(31, 73), accuracyMeters: 25);
DeliveryDetails details([DeliveryLocation? location]) => DeliveryDetails(
  name: 'Test User', phone: '03001234567', city: ' Demo City ', address: ' Demo street ',
  deliveryLocation: location);
OrderDraft draft([DeliveryLocation? location]) => OrderDraft(
  delivery: details(location), cart: CartContents([item()]));
Map<String, dynamic> withPin(OrderDraft order, Object? pin) {
  final data = order.toMap();
  data['delivery']['deliveryLocation'] = pin;
  return data;
}

void main() {
  test('legacy text-only order keeps exact schema and matches receipt', () {
    final order = draft();
    expect(order.delivery.toMap(), {'name': 'Test User', 'phone': '03001234567',
      'city': 'Demo City', 'address': 'Demo street'});
    expect(order.matchesStored({...order.toMap(), 'createdAt': Object()}), isTrue);
    expect(order.matchesStored(withPin(order, null)), isFalse);
    expect(order.matchesStored(withPin(order, manual.toMap())), isFalse);
  });
  test('manual and device pin snapshots contain only approved core keys', () {
    expect(draft(manual).delivery.toMap()['deliveryLocation'], {
      'latitude': 30.0, 'longitude': 70.0, 'source': 'manualPin'});
    expect(draft(device).delivery.toMap()['deliveryLocation'], {
      'latitude': 31.0, 'longitude': 73.0, 'source': 'device', 'accuracyMeters': 25.0});
    expect(draft(manual).totalPaisa, draft().totalPaisa);
    expect(draft(device).itemCount, draft().itemCount);
  });
  test('separately decoded nested maps match irrespective of map order and numeric coordinate representation', () {
    final order = draft(device);
    expect(order.matchesStored(withPin(order, {
      'accuracyMeters': 25, 'source': 'device', 'longitude': 73, 'latitude': 31,
    })), isTrue);
    expect(order.matchesStored({...order.toMap(), 'createdAt': 123}), isTrue);
  });
  test('every change in pin coordinates, source or accuracy invalidates recovered receipt', () {
    final order = draft(device);
    for (final different in [
      {...device.toMap(), 'latitude': 31.00000001},
      {...device.toMap(), 'longitude': 74},
      {...device.toMap(), 'accuracyMeters': 26},
      {...device.toMap(), 'source': 'manualPin'},
      DeliveryLocation.device(pin(31, 73)).toMap(),
      manual.toMap(),
    ]) {
      expect(order.matchesStored(withPin(order, different)), isFalse);
    }
  });
  test('missing, null, malformed and extra nested keys are never equal', () {
    final order = draft(manual);
    final missing = order.toMap();
    missing['delivery'].remove('deliveryLocation');
    expect(order.matchesStored(missing), isFalse);
    for (final invalid in [null, false, [], {}, '30,70',
      {...manual.toMap(), 'latitude': true}, {...manual.toMap(), 'latitude': '30'},
      {...manual.toMap(), 'latitude': double.nan}, {...manual.toMap(), 'longitude': double.infinity},
      {...manual.toMap(), 'raw': 'extra'}, {...manual.toMap(), 'addressBinding': {'city': 'Demo City'}},
      {'latitude': 30, 'longitude': 70, 'wrongKey': 'manualPin'}]) {
      expect(order.matchesStored(withPin(order, invalid)), isFalse);
    }
  });
  test('receipt must preserve delivery text, line values, status and exact top-level keys', () {
    final order = draft(manual);
    final changedAddress = order.toMap();
    changedAddress['delivery']['address'] = 'Other street';
    expect(order.matchesStored(changedAddress), isFalse);
    final changedLine = order.toMap();
    changedLine['items'][0]['quantity'] = 3;
    expect(order.matchesStored(changedLine), isFalse);
    expect(order.matchesStored({...order.toMap(), 'status': 'cancelled'}), isFalse);
    expect(order.matchesStored({...order.toMap(), 'extra': true}), isFalse);
    expect(order.matchesStored({...order.toMap(), 'itemCount': 2.0}), isFalse);
    final wrongInteger = order.toMap();
    wrongInteger['items'][0]['unitPricePaisa'] = 12345.0;
    expect(order.matchesStored(wrongInteger), isFalse);
  });
  test('list order is significant for multi-item order receipt', () {
    final second = CartItem(productId: 'q', quantity: 1,
      product: const Product(id: 'q', name: 'Second', description: '', pricePaisa: 500, imageUrl: ''));
    final order = OrderDraft(delivery: details(manual), cart: CartContents([item(), second]));
    final reversed = order.toMap();
    reversed['items'] = (reversed['items'] as List).reversed.toList();
    expect(order.matchesStored(reversed), isFalse);
  });
  test('snapshot is independent of serialized maps and later profile pin/address', () {
    final profile = UserProfile(name: 'Test User', phone: '03001234567',
      city: 'Demo City', address: 'Demo street', deliveryLocation: device);
    final order = draft(profile.deliveryLocation);
    final exported = order.toMap();
    exported['delivery']['deliveryLocation']['latitude'] = 32;
    exported['delivery']['address'] = 'Changed';
    final edited = UserProfile.fromMap(profile.toMap()..['address'] = 'New street');
    expect(edited.deliveryLocation, isNull);
    expect(order.delivery.address, 'Demo street');
    expect(order.delivery.deliveryLocation, device);
    expect(order.matchesStored(order.toMap()), isTrue);
    expect(order.matchesStored(exported), isFalse);
  });
  test('pin never substitutes required delivery fields or valid cart', () {
    expect(() => OrderDraft(delivery: DeliveryDetails(name: 'Test', phone: '03001234567',
      city: '', address: '', deliveryLocation: manual), cart: CartContents([item()])),
      throwsFormatException);
    expect(() => OrderDraft(delivery: details(manual), cart: CartContents([])),
      throwsFormatException);
  });
}
