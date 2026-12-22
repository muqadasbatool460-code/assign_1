import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/delivery_address_draft.dart';
import 'package:shopease/services/address_geocoder.dart';
import 'package:shopease/services/address_lookup_controller.dart';
import 'manual_pin_selection_test.dart' show pin;
import 'support/fake_address_geocoder.dart';

Future<void> waitForCall(FakeAddressGeocoder geocoder, int count) async {
  for (var i = 0; i < 40 && geocoder.calls.length < count; i++) {
    await Future<void>.delayed(Duration.zero);
  }
  expect(geocoder.calls.length, count);
}

void main() {
  late FakeAddressGeocoder geocoder;
  AddressLookupController? controller;
  late bool allowed;
  final a = DeliveryAddressDraft.tryCreate('City A','Street A')!;
  final b = DeliveryAddressDraft.tryCreate('City B','Street B')!;
  setUp(() { geocoder = FakeAddressGeocoder(); allowed = true; controller = null; });
  tearDown(() { controller?.dispose(); });
  AddressLookupController setup({Duration timeout = const Duration(seconds: 8),
      Duration debounce = Duration.zero, Duration minimumInterval = Duration.zero}) =>
    controller = AddressLookupController(geocoder: geocoder, allowed: () => allowed,
      timeout: timeout, debounce: debounce, minimumInterval: minimumInterval);

  test('provider mapper handles partial fields without invented address and deduplicates', () {
    final partial = AddressSuggestionMapper.fromFields(locality:'  City  ')!;
    expect(partial.city,'City');
    expect(partial.street,'');
    expect(AddressSuggestionMapper.fromFields(subThoroughfare:'12'), isNull);
    expect(AddressSuggestionMapper.fromFields(locality:'City',
      thoroughfare:'Main Road',subThoroughfare:'12',subLocality:'Area')!.street,'12 Main Road, Area');
    expect(AddressSuggestionMapper.distinct([a,a,b]), [a,b]);
    expect(DeliveryAddressDraft.tryCreate(List.filled(121,'c').join(),'Road'), isNull);
  });

  test('no lookup on candidate update; explicit action yields ambiguity without choosing', () async {
    final c = setup()..setCandidate(pin(31,73));
    expect(geocoder.calls,isEmpty);
    final pending = c.lookup();
    await waitForCall(geocoder,1);
    geocoder.finish([a,a,b]);
    await pending;
    expect(c.status,AddressLookupStatus.ambiguous);
    expect(c.suggestions,[a,b]);
    expect(geocoder.calls.single,pin(31,73));
  });

  test('cancel during debounce prevents any native request', () async {
    final c = setup(debounce:const Duration(milliseconds:10))..setCandidate(pin(31,73));
    final pending = c.lookup();
    c.cancel();
    await pending;
    expect(geocoder.calls,isEmpty);
    expect(c.status,AddressLookupStatus.idle);
  });

  test('moving pin discards late result, no overlapping native call', () async {
    final c = setup()..setCandidate(pin(31,73));
    final pending = c.lookup();
    await waitForCall(geocoder,1);
    c.setCandidate(pin(32,74));
    await c.lookup();
    expect(geocoder.calls.length,1);
    geocoder.finish([a]);
    await pending;
    expect(c.suggestions,isEmpty);
    final retry = c.lookup();
    await waitForCall(geocoder,2);
    geocoder.finish([b]);
    await retry;
    expect(c.suggestions,[b]);
    expect(geocoder.calls.last,pin(32,74));
  });

  test('timeout does not block manual review; native remains locked until settled', () async {
    final c = setup(timeout:const Duration(milliseconds:20))..setCandidate(pin(31,73));
    await c.lookup();
    expect(c.status,AddressLookupStatus.timeout);
    expect(c.canLookup,isFalse);
    geocoder.finish([a]);
    await Future<void>.delayed(Duration.zero);
    expect(c.suggestions,isEmpty);
    expect(c.canLookup,isTrue);
  });

  test('empty, offline and throttling produce distinct recoverable states', () async {
    final c = setup()..setCandidate(pin(31,73));
    final first = c.lookup();
    await waitForCall(geocoder,1);
    geocoder.finish([]);
    await first;
    expect(c.status,AddressLookupStatus.empty);
    final second = c.lookup();
    await waitForCall(geocoder,2);
    geocoder.responses.last.completeError(const AddressLookupException(AddressLookupError.offline));
    await second;
    expect(c.status,AddressLookupStatus.offline);
    final third = c.lookup();
    await waitForCall(geocoder,3);
    geocoder.responses.last.completeError(const AddressLookupException(AddressLookupError.rateLimited));
    await third;
    expect(c.status,AddressLookupStatus.rateLimited);
  });

  test('minimum interval limits repeated requests; session gate prevents lookup', () async {
    final c = setup(minimumInterval:const Duration(seconds:5))..setCandidate(pin(31,73));
    final pending = c.lookup();
    await waitForCall(geocoder,1);
    geocoder.finish([a]);
    await pending;
    await c.lookup();
    expect(c.status,AddressLookupStatus.rateLimited);
    allowed = false;
    await c.lookup();
    expect(geocoder.calls.length,1);
    expect(c.suggestions,isEmpty);
  });

  test('disposed coordinator ignores late native results', () async {
    final c = setup()..setCandidate(pin(31,73));
    final pending = c.lookup();
    await waitForCall(geocoder,1);
    c.dispose();
    controller = null;
    geocoder.finish([a]);
    await pending;
    expect(c.suggestions,isEmpty);
  });
}
