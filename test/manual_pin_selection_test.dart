import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/delivery_location.dart';
import 'package:shopease/services/manual_pin_selection.dart';
import 'package:shopease/services/map_provider.dart';

MapProviderConfig configured() => MapProviderConfig.resolve(mode: 'configured',
  approved: true, tileUrl: 'https://tiles.example.org/{z}/{x}/{y}.png',
  attribution: 'Example tiles', attributionUrl: 'https://tiles.example.org/license');
DeliveryCoordinate pin(double lat, double lng) =>
    DeliveryCoordinate.tryCreate(lat, lng)!;

void main() {
  test('rejects nonnumeric, nonfinite and out of bounds coordinates', () {
    for (final bad in <Object?>[null, '', '24.8', true, double.nan,
      double.infinity, double.negativeInfinity, 90.00001, -90.00001]) {
      expect(DeliveryCoordinate.tryCreate(bad, 0), isNull);
    }
    for (final bad in <Object?>[null, '0', false, double.nan, 180.00001, -180.00001]) {
      expect(DeliveryCoordinate.tryCreate(0, bad), isNull);
    }
    expect(pin(90, 180).displayable, isFalse);
    expect(pin(-90, -180).displayable, isFalse);
    expect(pin(DeliveryCoordinate.mercatorLimit, -180).displayable, isTrue);
    expect(pin(0, 0).displayable, isTrue);
  });

  test('manual value retains precision and uses approved core schema', () {
    final coordinate = pin(24.123456789, 67.987654321);
    final value = DeliveryLocation.manual(coordinate);
    expect(value.toMap(), {'latitude': 24.123456789,
      'longitude': 67.987654321, 'source': 'manualPin'});
    expect(DeliveryLocation.tryFromManualMap(value.toMap()), value);
    expect(() => DeliveryLocation.manual(pin(90, 0)), throwsArgumentError);
    for (final malformed in <Object?>[null, <String, Object>{},
      {'latitude': '24', 'longitude': 67, 'source': 'manualPin'},
      {'latitude': 24, 'longitude': 67, 'source': 'device'},
      {'latitude': 24, 'longitude': 67, 'source': 'manualPin', 'accuracyMeters': 1},
      {'latitude': 89, 'longitude': 67, 'source': 'manualPin'}]) {
      expect(DeliveryLocation.tryFromManualMap(malformed), isNull);
    }
  });

  test('no implicit camera pin and no selection before readiness', () {
    final draft = ManualPinDraft(config: configured());
    expect(draft.candidate, isNull);
    expect(draft.select(pin(31, 73)), isFalse);
    expect(draft.confirm(), isNull);
    draft.setMapReady(true);
    expect(draft.confirm(), isNull);
    expect(draft.select(pin(89, 0)), isFalse);
    expect(draft.select(pin(31, 73)), isTrue);
    expect(draft.select(pin(32, 74)), isTrue);
    final confirmed = draft.confirm()!;
    expect(confirmed.deliveryLocation!.coordinate, pin(32, 74));
    expect(draft.confirm(), isNull);
    expect(draft.select(pin(0, 0)), isFalse);
  });

  test('retry retains draft but temporarily blocks confirmation', () {
    final draft = ManualPinDraft(config: configured())..setMapReady(true);
    draft.select(pin(31, 73));
    draft.setMapReady(false);
    expect(draft.candidate, pin(31, 73));
    expect(draft.confirm(), isNull);
    expect(draft.select(pin(0, 0)), isFalse);
    draft.setMapReady(true);
    expect(draft.canConfirm, isTrue);
    draft.clear();
    expect(draft.candidate, isNull);
    expect(draft.canConfirm, isFalse);
  });

  test('edit transaction cancel does not change the confirmed selection', () {
    final previous = DeliveryLocation.manual(pin(31, 73));
    final draft = ManualPinDraft(config: configured(),
      initial: ManualPinSelection.existingDelivery(previous))..setMapReady(true);
    expect(draft.candidate, previous.coordinate);
    draft.select(pin(32, 74));
    draft.cancel();
    expect(draft.confirm(), isNull);
    expect(draft.candidate, isNull);
    expect(previous.coordinate, pin(31, 73));
    draft.setMapReady(true);
    expect(draft.select(pin(0, 0)), isFalse);
  });

  test('classroom pin cannot become a delivery value or seed a real edit', () {
    final real = ManualPinSelection.existingDelivery(DeliveryLocation.manual(pin(31, 73)));
    final demo = MapProviderConfig.resolve(mode: 'demo');
    final draft = ManualPinDraft(config: demo, initial: real)..setMapReady(true);
    expect(draft.candidate, isNull);
    draft.select(pin(32, 74));
    final practice = draft.confirm()!;
    expect(practice.isClassroom, isTrue);
    expect(practice.deliveryLocation, isNull);
    expect(ManualPinDraft(config: configured(), initial: practice).candidate, isNull);
    expect(ManualPinDraft(config: demo, initial: practice).candidate, pin(32, 74));
  });

  test('disabled provider stays closed even with a previous pin', () {
    final draft = ManualPinDraft(config: MapProviderConfig.resolve(mode: 'disabled'),
      initial: ManualPinSelection.existingDelivery(DeliveryLocation.manual(pin(31, 73))))
      ..setMapReady(true);
    expect(draft.candidate, isNull);
    expect(draft.select(pin(0, 0)), isFalse);
    expect(draft.confirm(), isNull);
  });
}
