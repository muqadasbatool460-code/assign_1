import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/delivery_location.dart';
import 'package:shopease/models/delivery_address_draft.dart';
import 'package:shopease/models/device_location_fix.dart';
import 'package:shopease/services/manual_pin_selection.dart';
import 'package:shopease/services/map_provider.dart';
import 'manual_pin_selection_test.dart' show configured, pin;
import 'device_location_fix_test.dart' show now, sample;

DeviceLocationFix fix({double? accuracy = 250}) => DeviceLocationFix.tryCreate(
  sample(accuracy: accuracy), precision: DevicePrecision.approximate, now: now)!;

void main() {
  test('device core map roundtrip preserves optional accuracy; manual parser remains strict', () {
    final location = DeliveryLocation.device(pin(31.123456789,73.987654321), accuracyMeters: 250);
    expect(location.toMap(), {'latitude':31.123456789,'longitude':73.987654321,
      'source':'device','accuracyMeters':250.0});
    expect(DeliveryLocation.tryFromMap(location.toMap()), location);
    expect(DeliveryLocation.tryFromManualMap(location.toMap()), isNull);
    expect(DeliveryLocation.tryFromMap(DeliveryLocation.device(pin(31,73)).toMap())!.accuracyMeters, isNull);
    expect(DeliveryLocation.manual(pin(31,73)), isNot(DeliveryLocation.device(pin(31,73))));
  });

  test('device parser rejects malformed accuracy, extra fields and invalid coordinates', () {
    for (final bad in <Object?>[null, 0, -1, '10', true, double.nan, double.infinity, 20100001]) {
      expect(DeliveryLocation.tryFromMap({'latitude':31, 'longitude':73,
        'source':'device', 'accuracyMeters':bad}), isNull);
    }
    expect(DeliveryLocation.tryFromMap({'latitude':31,'longitude':73,'source':'device','extra':1}), isNull);
    expect(DeliveryLocation.tryFromMap({'latitude':89,'longitude':73,'source':'device'}), isNull);
    expect(() => DeliveryLocation.device(pin(31,73), accuracyMeters: -1), throwsArgumentError);
  });

  test('fresh device pin is only a draft and explicit confirmation carries provenance', () {
    final draft = ManualPinDraft(config: configured(), now: () => now);
    expect(draft.selectDevice(fix()), isFalse);
    draft.setMapReady(true);
    expect(draft.selectDevice(fix()), isTrue);
    expect(draft.deviceFix!.precision, DevicePrecision.approximate);
    final result = draft.confirm()!;
    expect(result.deliveryLocation!.source, 'device');
    expect(result.deliveryLocation!.accuracyMeters, 250);
    expect(draft.confirm(), isNull);
  });

  test('manual reposition erases accuracy, even at same coordinate', () {
    final draft = ManualPinDraft(config: configured(), now: () => now)..setMapReady(true);
    draft.selectDevice(fix());
    draft.select(draft.candidate!);
    expect(draft.deviceFix, isNull);
    expect(draft.confirm()!.deliveryLocation!.toMap().containsKey('accuracyMeters'), isFalse);
  });

  test('expired fix cannot confirm; fresh manual tap can confirm afterwards', () {
    var clock = now;
    final draft = ManualPinDraft(config: configured(), now: () => clock)..setMapReady(true);
    draft.selectDevice(fix());
    clock = now.add(const Duration(seconds: 61));
    expect(draft.deviceFixExpired, isTrue);
    expect(draft.confirm(), isNull);
    expect(draft.selectDevice(fix()), isFalse);
    expect(draft.select(draft.candidate!), isTrue);
    expect(draft.confirm()!.deliveryLocation!.source, 'manualPin');
  });

  test('demo never accepts real GPS or reviewed address', () {
    final draft = ManualPinDraft(config: MapProviderConfig.resolve(mode:'demo'),
      now: () => now)..setMapReady(true);
    expect(draft.selectDevice(fix()), isFalse);
    draft.select(pin(31,73));
    expect(draft.reviewAddress(pin(31,73),DeliveryAddressDraft.tryCreate('City','Road')), isFalse);
    final selection = draft.confirm()!;
    expect(selection.deliveryLocation, isNull);
    expect(selection.address, isNull);
  });

  test('address not silently bound after pin movement; review exact candidate', () {
    final address = DeliveryAddressDraft.tryCreate('City', 'Street')!;
    final draft = ManualPinDraft(config: configured(), initialAddress: address)..setMapReady(true);
    draft.select(pin(31,73));
    expect(draft.addressNeedsReview, isTrue);
    expect(draft.reviewAddress(pin(32,74), address), isFalse);
    expect(draft.reviewAddress(pin(31,73), address), isTrue);
    draft.select(pin(32,74));
    expect(draft.address, address);
    expect(draft.addressNeedsReview, isTrue);
    expect(draft.confirm()!.address, isNull);
  });

  test('confirmed reviewed text can reopen and cancel without altering original', () {
    final address = DeliveryAddressDraft.tryCreate('City', 'Street')!;
    final original = ManualPinSelection.existingDelivery(
      DeliveryLocation.device(pin(31,73), accuracyMeters: 30), address: address);
    final draft = ManualPinDraft(config: configured(), initial: original)..setMapReady(true);
    expect(draft.deviceFixExpired, isFalse);
    expect(draft.reviewAddress(pin(31,73), null), isTrue);
    draft.cancel();
    expect(original.address, address);
    expect(original.deliveryLocation!.accuracyMeters, 30);
  });
}
