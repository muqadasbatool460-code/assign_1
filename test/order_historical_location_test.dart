import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/delivery_location.dart';
import 'package:shopease/models/order_history.dart';
import 'package:shopease/services/destination_maps.dart';
import 'order_history_test.dart' show savedData;

const manual = <String, dynamic>{
  'latitude': 31.123456789,
  'longitude': 72.987654321,
  'source': 'manualPin',
};

Map<String, dynamic> dataWithPin(Object? pin) {
  final data = savedData();
  data['delivery'] = Map<String, dynamic>.from(data['delivery'] as Map)
    ..['deliveryLocation'] = pin;
  return data;
}

SavedOrder parse(Map<String, dynamic> data) =>
    SavedOrder.fromMap('historical', data, DateTime.utc(2026));

void main() {
  test('legacy order has no pin and is not marked corrupt', () {
    final order = parse(savedData());
    expect(order.delivery.deliveryLocation, isNull);
    expect(order.hasUnusableDeliveryLocation, isFalse);
    expect(order.delivery.address, 'House 1');
    expect(order.totalPaisa, 24690);
  });

  test('manual historical location preserves unrounded coordinates', () {
    final order = parse(dataWithPin(manual));
    expect(order.delivery.deliveryLocation!.toMap(), manual);
    expect(order.hasUnusableDeliveryLocation, isFalse);
    expect(order.delivery.toMap()['deliveryLocation'], manual);
  });

  test('device locations with and without measured accuracy are retained', () {
    for (final raw in [
      {...manual, 'source': 'device'},
      {...manual, 'source': 'device', 'accuracyMeters': 32.25},
    ]) {
      final order = parse(dataWithPin(raw));
      expect(order.delivery.deliveryLocation!.toMap(), raw);
      expect(order.hasUnusableDeliveryLocation, isFalse);
    }
  });

  test('invalid optional pin never drops an otherwise valid order', () {
    final invalid = <Object?>[
      null, true, 12, '31,72', [], {},
      {'latitude': 31, 'longitude': 72},
      {...manual, 'latitude': '31'},
      {...manual, 'longitude': true},
      {...manual, 'latitude': double.nan},
      {...manual, 'longitude': double.infinity},
      {...manual, 'latitude': 85.06},
      {...manual, 'longitude': -180.1},
      {...manual, 'source': 'gps'},
      {...manual, 'accuracyMeters': 10},
      {...manual, 'addressBinding': {'city': 'Old', 'address': 'Old street'}},
      {...manual, 'source': 'device', 'accuracyMeters': 0},
      {...manual, 'source': 'device', 'accuracyMeters': null},
      {...manual, 'source': 'device', 'accuracyMeters': double.nan},
      {...manual, 'source': 'device', 'accuracyMeters': 20100001},
      {...manual, 'source': 'device', 'accuracyMeters': '21'},
      {...manual, 'orderId': 'private'},
    ];
    for (final raw in invalid) {
      final order = parse(dataWithPin(raw));
      expect(order.delivery.deliveryLocation, isNull);
      expect(order.hasUnusableDeliveryLocation, isTrue);
      expect(order.delivery.address, 'House 1');
      expect(order.totalPaisa, 24690);
      expect(order.items.single.name, 'Original product');
    }
  });

  test('required order data is still validated if optional pin is valid or corrupt', () {
    for (final raw in [manual, null]) {
      final badTotal = dataWithPin(raw)..['totalPaisa'] = 99;
      expect(() => parse(badTotal), throwsFormatException);
      final badAddress = dataWithPin(raw);
      (badAddress['delivery'] as Map)['address'] = '';
      expect(() => parse(badAddress), throwsFormatException);
    }
  });

  test('loaded historical location and text are independent of later source/profile edits', () {
    final mutablePin = Map<String, dynamic>.of(manual);
    final data = dataWithPin(mutablePin);
    final original = parse(data);
    mutablePin['latitude'] = 35.5;
    final delivery = data['delivery'] as Map;
    delivery['city'] = 'Changed profile city';
    delivery['address'] = 'Changed profile address';
    final later = parse(data);
    expect(original.delivery.city, 'Lahore');
    expect(original.delivery.address, 'House 1');
    expect(original.delivery.deliveryLocation!.coordinate.latitude, manual['latitude']);
    expect(later.delivery.deliveryLocation!.coordinate.latitude, 35.5);
    expect(later.delivery.address, 'Changed profile address');
  });

  test('valid map bounds support integral input without clamping the pin', () {
    final order = parse(dataWithPin({...manual,
      'latitude': DeliveryCoordinate.mercatorLimit, 'longitude': -180}));
    expect(order.delivery.deliveryLocation!.coordinate.longitude, -180.0);
    expect(order.delivery.deliveryLocation!.coordinate.latitude,
      DeliveryCoordinate.mercatorLimit);
  });

  test('destination URL has exactly the two coordinate search parameters', () {
    final pin = parse(dataWithPin(manual)).delivery.deliveryLocation!.coordinate;
    final uri = destinationMapsUri(pin)!;
    expect(uri.scheme, 'https');
    expect(uri.host, 'www.google.com');
    expect(uri.path, '/maps/search/');
    expect(uri.queryParameters, {
      'api': '1', 'query': '31.123456789,72.987654321',
    });
    expect(uri.hasFragment, isFalse);
    expect(uri.userInfo, isEmpty);
    expect(uri.toString(), contains('%2C'));
    expect(uri.toString(), isNot(contains('historical')));
    expect(uri.toString(), isNot(contains('House')));
  });

  test('external URL rejects a geographic but nonrenderable pin', () {
    expect(destinationMapsUri(DeliveryCoordinate.tryCreate(89, 0)!), isNull);
  });
}
