import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/delivery_address_draft.dart';
import 'package:shopease/models/delivery_location.dart';
import 'package:shopease/models/order.dart';
import 'package:shopease/models/user_profile.dart';
import 'package:shopease/screens/checkout_screen.dart';
import 'package:shopease/screens/manual_location_picker_screen.dart';
import 'package:shopease/services/manual_pin_selection.dart';
import 'package:shopease/services/map_provider.dart';
import 'package:shopease/theme/app_theme.dart';
import 'checkout_autofill_test.dart' show ProfileFake, field, text;
import 'checkout_screen_test.dart' show FakeOrders, cart;
import 'manual_pin_selection_test.dart' show configured, pin;
import 'manual_location_picker_test.dart' show ready, confirmEnabled;
import 'map_preview_test.dart' show FakeMap, key, open, demo;
import 'support/fake_device_location.dart';

final savedPin = DeliveryLocation.device(pin(30, 70), accuracyMeters: 35);
final otherPin = DeliveryLocation.manual(pin(31, 73));
UserProfile saved() => UserProfile(name: 'Test User', phone: '03001234567',
    city: 'Demo City', address: 'Demo street', deliveryLocation: savedPin);
ManualPinSelection selection() => ManualPinSelection.existingDelivery(otherPin,
    address: DeliveryAddressDraft.tryCreate('Other City', 'Other street'));

Future<void> press(WidgetTester tester, String id, {bool settle = true}) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  await tester.ensureVisible(key(id));
  await tester.tap(key(id));
  if (settle) { await tester.pumpAndSettle(); } else { await tester.pump(); }
}

void main() {
  late FakeLocationSession session;
  setUp(() => session = FakeLocationSession());
  tearDown(() async => session.close());

  Future<void> mount(WidgetTester t, FakeOrders orders, ProfileFake profile, {
    CheckoutLocationPicker? picker, MapProviderConfig? config,
    bool settle = true, Brightness brightness = Brightness.light,
    Size size = const Size(600, 1200), void Function(OrderReceipt?)? onReceipt,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(MaterialApp(theme: AppTheme.build(brightness),
      home: Builder(builder: (context) => Scaffold(body: TextButton(
        onPressed: () async {
          final receipt = await Navigator.of(context).push<OrderReceipt>(
            MaterialPageRoute(builder: (_) => CheckoutScreen(cart: cart,
              repository: orders, profileRepository: profile, locationSession: session,
              mapConfig: config ?? configured(), locationPicker: picker)));
          onReceipt?.call(receipt);
        }, child: const Text('Open checkout'))))));
    await t.tap(find.text('Open checkout'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    if (settle) await t.pumpAndSettle();
  }

  testWidgets('saved profile pin autofills and is frozen into order without profile writes', (t) async {
    final profile = ProfileFake()..profile = saved();
    final orders = FakeOrders();
    OrderReceipt? receipt;
    await mount(t, orders, profile, onReceipt: (r) => receipt = r);
    expect(find.text('Saved profile pin'), findsOneWidget);
    expect(text(t,'city'), 'Demo City');
    await press(t,'place-order');
    expect(orders.drafts.single.delivery.deliveryLocation, savedPin);
    expect(receipt?.totalPaisa, 24690);
    expect(profile.saves, 0);
  });

  testWidgets('typing then erasing city blocks late pin but leaves other field autofill', (t) async {
    final profile = ProfileFake()..pending = Completer<UserProfile>();
    final orders = FakeOrders();
    await mount(t, orders, profile, settle: false);
    await t.ensureVisible(field('city'));
    await t.enterText(field('city'), 'Temporary');
    await t.enterText(field('city'), '');
    profile.pending!.complete(saved());
    await t.pumpAndSettle();
    expect(text(t,'city'), '');
    expect(text(t,'address'), 'Demo street');
    expect(find.text('No pin selected'), findsOneWidget);
    expect(profile.saves,0);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('opening and cancelling picker while profile loads keeps address group untouched', (t) async {
    final profile = ProfileFake()..pending = Completer<UserProfile>();
    final reply = Completer<ManualPinSelection?>();
    await mount(t, FakeOrders(), profile, settle: false,
      picker: (_, initial, address) {
        expect(initial,isNull); expect(address,isNull);
        return reply.future;
      });
    await press(t, 'checkout-select-location', settle: false);
    profile.pending!.complete(saved());
    await t.pumpAndSettle();
    expect(t.widget<ElevatedButton>(key('place-order')).onPressed,isNull);
    reply.complete(null);
    await t.pumpAndSettle();
    expect(text(t,'city'),'');
    expect(text(t,'address'),'');
    expect(text(t,'name'),'Test User');
    expect(find.text('No pin selected'),findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('explicit text-only selection before profile response blocks late pin', (t) async {
    final profile = ProfileFake()..pending = Completer<UserProfile>();
    final orders = FakeOrders();
    await mount(t, orders, profile, settle: false);
    await press(t,'checkout-text-only',settle:false);
    profile.pending!.complete(saved());
    await t.pumpAndSettle();
    expect(text(t,'city'),'Demo City');
    expect(find.text('No pin selected'),findsOneWidget);
    await press(t,'place-order');
    expect(orders.drafts.single.delivery.deliveryLocation,isNull);
    expect(profile.saves,0);
  });

  testWidgets('one-off override wins over late profile and never edits the saved profile', (t) async {
    final profile = ProfileFake()..pending = Completer<UserProfile>();
    final reply = Completer<ManualPinSelection?>();
    final orders = FakeOrders();
    await mount(t, orders, profile, settle:false, picker: (_, _, _) => reply.future);
    await press(t,'checkout-select-location',settle:false);
    reply.complete(selection());
    await t.pump();
    profile.pending!.complete(saved());
    await t.pumpAndSettle();
    expect(text(t,'city'),'Other City');
    expect(text(t,'address'),'Other street');
    expect(find.text('Selected delivery pin'),findsOneWidget);
    await press(t,'place-order');
    expect(orders.drafts.single.delivery.deliveryLocation,otherPin);
    expect(profile.saves,0);
  });

  testWidgets('cancel editing an existing saved pin keeps original delivery', (t) async {
    final profile = ProfileFake()..profile = saved();
    final orders = FakeOrders();
    await mount(t, orders, profile, picker: (_, initial, address) async {
      expect(initial,savedPin); expect(address?.street,'Demo street');
      return null;
    });
    await press(t,'checkout-select-location');
    expect(find.text('Saved profile pin'),findsOneWidget);
    await press(t,'place-order');
    expect(orders.drafts.single.delivery.deliveryLocation,savedPin);
    expect(profile.saves,0);
  });

  testWidgets('city or street edit invalidates the pin permanently even if text is restored', (t) async {
    final profile = ProfileFake()..profile = saved();
    final orders = FakeOrders();
    await mount(t, orders, profile);
    await t.ensureVisible(field('address'));
    await t.enterText(field('address'),'Different street');
    await t.enterText(field('address'),'Demo street');
    await t.pump();
    expect(find.text('No pin selected'),findsOneWidget);
    await press(t,'place-order');
    expect(orders.drafts.single.delivery.deliveryLocation,isNull);
    expect(profile.saves,0);
  });

  testWidgets('malformed or legacy stale profile location falls back to text', (t) async {
    final profile = ProfileFake()..profile = UserProfile.fromMap(saved().toMap()..['city']='Edited City');
    final orders = FakeOrders();
    await mount(t, orders, profile);
    expect(text(t,'city'),'Edited City');
    expect(find.text('No pin selected'),findsOneWidget);
    await press(t,'place-order');
    expect(orders.drafts.single.delivery.deliveryLocation,isNull);
  });

  testWidgets('uncertain commit locks fields and pin; retry uses exact same attempt and snapshot', (t) async {
    final profile = ProfileFake()..profile = saved();
    final orders = FakeOrders()..fail = true;
    await mount(t, orders, profile);
    await press(t,'place-order');
    expect(key('checkout-location-locked'),findsOneWidget);
    expect(key('checkout-select-location'),findsNothing);
    expect(key('checkout-text-only'),findsNothing);
    expect(t.widget<TextFormField>(field('city')).enabled,isFalse);
    profile.profile = UserProfile.fromMap(saved().toMap()..['address']='New street');
    orders.fail = false;
    await press(t,'place-order');
    expect(orders.attempts,['attempt-1','attempt-1']);
    expect(identical(orders.drafts.first,orders.drafts.last),isTrue);
    expect(orders.drafts.last.delivery.deliveryLocation,savedPin);
    expect(orders.drafts.last.delivery.address,'Demo street');
    expect(profile.saves,0);
  });

  testWidgets('logout rejects late picker and hides profile data', (t) async {
    final profile = ProfileFake()..profile = saved();
    final reply = Completer<ManualPinSelection?>();
    final orders = FakeOrders();
    await mount(t, orders, profile,picker:(_,_,_)=>reply.future);
    await press(t,'checkout-select-location',settle:false);
    session.end();
    reply.complete(selection());
    await t.pumpAndSettle();
    expect(find.text('Your session has ended. Sign in again.'),findsOneWidget);
    expect(field('address'),findsNothing);
    expect(orders.attempts,isEmpty);
    expect(profile.saves,0);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('disabled or classroom map still permits text-only checkout', (t) async {
    final profile = ProfileFake()..profile = saved();
    final orders = FakeOrders();
    await mount(t, orders, profile, config: demo(),
      picker:(_,_,_) async { fail('Classroom cannot pick private locations'); });
    expect(t.widget<OutlinedButton>(key('checkout-select-location')).onPressed,isNull);
    await press(t,'checkout-text-only');
    await press(t,'place-order');
    expect(orders.drafts.single.delivery.deliveryLocation,isNull);
  });

  testWidgets('private one-off delivery pin in demo build is stored only with order', (t) async {
    final profile = ProfileFake()..profile = saved();
    final orders = FakeOrders();
    await mount(t, orders, profile, config: demo());
    expect(t.widget<OutlinedButton>(key('checkout-select-location')).onPressed, isNull);
    await press(t, 'checkout-private-location');
    expect(find.text('Private delivery pin'), findsOneWidget);
    for (final entry in {'private-latitude': '31.25', 'private-longitude': '73.5'}.entries) {
      await t.ensureVisible(key(entry.key));
      await t.pumpAndSettle();
      await t.enterText(key(entry.key), entry.value);
      await t.pumpAndSettle();
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await press(t, 'private-review');
    await press(t, 'private-confirm');
    expect(orders.drafts, isEmpty);
    expect(profile.saves, 0);
    await press(t, 'place-order');
    final delivery = orders.drafts.single.delivery;
    expect(delivery.deliveryLocation?.coordinate.latitude, 31.25);
    expect(delivery.deliveryLocation?.coordinate.longitude, 73.5);
    expect(delivery.deliveryLocation?.source, 'manualPin');
    expect(profile.saves, 0);
  });

  testWidgets('real reusable picker with fake tiles requires reviewed address for one-off pin', (t) async {
    final profile = ProfileFake()..profile = saved();
    final orders = FakeOrders();
    final map = FakeMap();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await mount(t, orders, profile, picker:(context,initial,address) =>
      pickDeliverySelection(context,config:configured(),initial:initial,
        initialAddress:address,session:session,surfaceBuilder:map.build,
        requireReviewedAddress:true));
    await press(t,'checkout-select-location');
    await open(t);
    await ready(t,map);
    expect(map.spec!.selectedPin,savedPin.coordinate);
    map.spec!.onPinTap!(otherPin.coordinate);
    await t.pump();
    expect(confirmEnabled(t),isFalse);
    await press(t,'picker-review-address');
    await t.enterText(key('address-city'),'Other City');
    await t.enterText(key('address-street'),'Other street');
    await press(t,'address-confirm');
    expect(confirmEnabled(t),isTrue);
    await press(t,'picker-confirm');
    await press(t,'place-order');
    expect(orders.drafts.single.delivery.deliveryLocation,otherPin);
    expect(orders.drafts.single.delivery.address,'Other street');
    expect(profile.saves,0);
  });

  testWidgets('editing contact name does not suppress valid saved pin autofill', (t) async {
    final profile = ProfileFake()..pending = Completer<UserProfile>();
    final orders = FakeOrders();
    await mount(t, orders, profile, settle:false);
    await t.enterText(field('name'),'Custom Name');
    profile.pending!.complete(saved());
    await t.pumpAndSettle();
    expect(text(t,'name'),'Custom Name');
    expect(find.text('Saved profile pin'),findsOneWidget);
    await press(t,'place-order');
    expect(orders.drafts.single.delivery.name,'Custom Name');
    expect(orders.drafts.single.delivery.deliveryLocation,savedPin);
  });

  testWidgets('late profile completion cannot change an in-flight manual order', (t) async {
    final profile = ProfileFake()..pending = Completer<UserProfile>();
    final orders = FakeOrders()..pending = Completer<OrderReceipt>();
    await mount(t, orders, profile, settle:false);
    for (final entry in {'name':'Manual Name','phone':'03001234567',
      'city':'Manual City','address':'Manual street'}.entries) {
      await t.ensureVisible(field(entry.key));
      await t.enterText(field(entry.key),entry.value);
    }
    await press(t,'place-order',settle:false);
    expect(orders.drafts.single.delivery.deliveryLocation,isNull);
    profile.pending!.complete(saved());
    await t.pump();
    expect(text(t,'address'),'Manual street');
    expect(key('checkout-location-locked'),findsOneWidget);
    orders.pending!.complete(const OrderReceipt(id:'attempt-1',totalPaisa:24690));
    await t.pumpAndSettle();
    expect(orders.drafts.single.delivery.address,'Manual street');
    expect(profile.saves,0);
  });

  testWidgets('logout during commit ignores late confirmed receipt and clears protected form', (t) async {
    final profile = ProfileFake()..profile = saved();
    final orders = FakeOrders()..pending = Completer<OrderReceipt>();
    OrderReceipt? receipt;
    await mount(t, orders, profile,onReceipt:(r)=>receipt=r);
    await press(t,'place-order',settle:false);
    session.end();
    orders.pending!.complete(const OrderReceipt(id:'attempt-1',totalPaisa:24690));
    await t.pumpAndSettle();
    expect(receipt,isNull);
    expect(field('address'),findsNothing);
    expect(find.text('Your session has ended. Sign in again.'),findsOneWidget);
    expect(orders.attempts.length,1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('incomplete picker result cannot replace saved profile pin', (t) async {
    final profile = ProfileFake()..profile = saved();
    final orders = FakeOrders();
    await mount(t, orders, profile,picker:(_,_,_) async =>
      ManualPinSelection.existingDelivery(otherPin));
    await press(t,'checkout-select-location');
    expect(find.text('Saved profile pin'),findsOneWidget);
    expect(text(t,'address'),'Demo street');
    await press(t,'place-order');
    expect(orders.drafts.single.delivery.deliveryLocation,savedPin);
    expect(profile.saves,0);
  });

  testWidgets('dark narrow layout with saved pin remains scrollable', (t) async {
    final profile = ProfileFake()..profile = saved();
    final orders = FakeOrders();
    await mount(t, orders, profile, brightness:Brightness.dark,
      config: MapProviderConfig.resolve(mode:'disabled'),size:const Size(320,600));
    await press(t,'checkout-text-only');
    await press(t,'place-order');
    expect(orders.drafts.single.delivery.deliveryLocation,isNull);
    expect(t.takeException(),isNull);
  });
}
