import 'dart:async';
import 'package:shopease/models/delivery_address_draft.dart';
import 'package:shopease/models/delivery_location.dart';
import 'package:shopease/services/address_geocoder.dart';

class FakeAddressGeocoder implements AddressGeocoder {
  @override
  bool supported = true;
  final calls = <DeliveryCoordinate>[];
  final responses = <Completer<List<DeliveryAddressDraft>>>[];

  @override
  Future<List<DeliveryAddressDraft>> reverse(DeliveryCoordinate coordinate) {
    calls.add(coordinate);
    final completer = Completer<List<DeliveryAddressDraft>>();
    responses.add(completer);
    return completer.future;
  }

  void finish(List<DeliveryAddressDraft> values) => responses.last.complete(values);
}
