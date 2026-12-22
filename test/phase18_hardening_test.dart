import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/delivery_address_draft.dart';
import 'package:shopease/models/delivery_location.dart';
import 'package:shopease/models/device_location_fix.dart';
import 'package:shopease/screens/cart_screen.dart';
import 'package:shopease/screens/map_preview_screen.dart';
import 'package:shopease/screens/device_location_screen.dart';
import 'package:shopease/screens/delivery_address_review_screen.dart';
import 'package:shopease/services/device_location_platform.dart';
import 'package:shopease/services/location_service.dart';
import 'package:shopease/services/map_provider.dart';
import 'package:shopease/theme/app_theme.dart';
import 'package:shopease/utils/bounded_async.dart';
import 'package:shopease/widgets/delivery_map.dart';
import 'package:shopease/widgets/map_surface.dart';
import 'cart_screen_test.dart' show FakeCart, UnusedOrderRepository, control;
import 'map_preview_test.dart' show FakeMap, key, tapVisible;
import 'manual_pin_selection_test.dart' show configured, pin;
import 'support/fake_address_geocoder.dart';
import 'support/fake_device_location.dart';

class RevokedWhileChecking extends FakeLocationPlatform {
  @override
  Future<DevicePrecision> getPrecision() async {
    final result = await super.getPrecision();
    permission = DevicePermission.denied;
    return result;
  }
}

Future<void> showMap(WidgetTester tester) async {
  await tapVisible(tester, key('map-open'));
  await tester.pump();
}

Widget mapPage(FakeMap map, {bool historical = false,
  bool Function()? active, Brightness brightness = Brightness.light,
  double textScale = 1}) => MaterialApp(theme: AppTheme.build(brightness),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!),
  home: Scaffold(body: DeliveryMap(config: configured(),
    historicalDestination: historical ? pin(31, 72) : null,
    destinationIsActive: active,
    surfaceBuilder: map.build,
    onPinSelected: historical ? null : (_) {},
  )));

void main() {
  test('approved private tile provider has no persistent cache', () {
    final provider = createRasterTileProvider(configured()) as NetworkTileProvider;
    expect(provider.cachingProvider, isA<DisabledMapCachingProvider>());
    expect(provider.abortObsoleteRequests, isTrue);
    expect(provider.silenceExceptions, isFalse);
    provider.dispose();
  });

  test('disabled provider cannot construct a network tile provider', () {
    expect(() => createRasterTileProvider(MapProviderConfig.resolve(mode: 'disabled')),
      throwsStateError);
  });

  test('revoked permission during preliminary checks never opens a sample', () async {
    final platform = RevokedWhileChecking();
    final session = FakeLocationSession();
    final service = LocationService(platform: platform, session: session);
    try {
      await service.acquire();
      expect(service.status, LocationStatus.denied);
      expect(platform.samples, isEmpty);
      expect(platform.calls.where((call) => call == 'check').length, 2);
      expect(platform.calls.where((call) => call == 'request'), isEmpty);
    } finally {
      service.dispose();
      await platform.close();
      await session.close();
    }
  });

  test('bounded map preserves ordering and limits concurrent reads', () async {
    var inFlight = 0;
    var peak = 0;
    var batches = 0;
    final result = await mapInBatches<int, int>(List.generate(25, (i) => i),
      maxConcurrent: 4, beforeBatch: () => batches++,
      convert: (i) async {
        inFlight++;
        if (inFlight > peak) peak = inFlight;
        await Future<void>.delayed(Duration.zero);
        inFlight--;
        return i * 2;
      });
    expect(result, List.generate(25, (i) => i * 2));
    expect(peak, 4);
    expect(batches, 7);
    expect(inFlight, 0);
  });

  test('bounded map stops scheduling after session invalidation', () async {
    var current = true;
    final calls = <int>[];
    final result = mapInBatches<int, int>([1, 2, 3, 4, 5],
      maxConcurrent: 2, beforeBatch: () {
        if (!current) throw StateError('session-ended');
      }, convert: (i) async { calls.add(i); current = false; return i; });
    await expectLater(result, throwsStateError);
    expect(calls, [1, 2]);
  });

  test('failed bounded batch does not schedule later product reads', () async {
    final calls = <int>[];
    final result = mapInBatches<int, int>([1, 2, 3, 4], maxConcurrent: 2,
      beforeBatch: () {}, convert: (i) async {
        calls.add(i);
        if (i == 1) throw StateError('read failed');
        return i;
      });
    await expectLater(result, throwsStateError);
    expect(calls, [1, 2]);
  });

  testWidgets('backgrounding historical map detaches surface and requires fresh consent', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final map = FakeMap();
    await tester.pumpWidget(mapPage(map, historical: true));
    await showMap(tester);
    final old = map.spec!;
    old.onReady(map.port);
    old.onTileResult(true);
    await tester.pump();
    final builds = map.builds;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(find.text('Map paused'), findsOneWidget);
    expect(key('map-status'), findsNothing);
    expect(key('map-open'), findsNothing);
    old.onTileResult(false);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(key('map-open'), findsOneWidget);
    expect(map.builds, builds);
    await showMap(tester);
    expect(map.spec!.initialViewport.latitude, 31);
    expect(map.spec!.initialViewport.longitude, 72);
    old.onTileResult(true);
    await tester.pump();
    expect(find.text('Loading map…'), findsOneWidget);
    map.spec!.onTileResult(true);
    await tester.pump();
    expect(find.text('Map ready'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('inactive native permission overlay does not reset map consent', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final map = FakeMap();
    await tester.pumpWidget(mapPage(map));
    await showMap(tester);
    map.spec!.onReady(map.port);
    map.spec!.onTileResult(true);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(key('map-open'), findsNothing);
    expect(find.text('Map ready'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Map ready'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('manual map session predicate blocks stale callback before next frame', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final map = FakeMap();
    var active = true;
    var selections = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: DeliveryMap(
      config: configured(), surfaceBuilder: map.build,
      destinationIsActive: () => active, onPinSelected: (_) => selections++))));
    await showMap(tester);
    final spec = map.spec!;
    spec.onReady(map.port);
    spec.onTileResult(true);
    await tester.pump();
    active = false;
    spec.onPinTap!(pin(30, 70));
    expect(selections, 0);
    spec.onTileResult(false);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('same-frame duplicate open/retry does not create extra surface attempts', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final map = FakeMap();
    await tester.pumpWidget(mapPage(map));
    final open = tester.widget<FilledButton>(key('map-open')).onPressed!;
    open();
    open();
    await tester.pump();
    final first = map.spec!;
    first.onReady(map.port);
    first.onTileResult(false);
    await tester.pump();
    final retry = tester.widget<TextButton>(key('map-retry')).onPressed!;
    retry();
    retry();
    await tester.pump();
    final next = map.spec!;
    first.onTileResult(true);
    await tester.pump();
    expect(find.text('Loading map…'), findsOneWidget);
    next.onReady(map.port);
    next.onTileResult(true);
    await tester.pump();
    expect(find.text('Map ready'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('compact map with large text stays bounded in $brightness', (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.binding.setSurfaceSize(const Size(200, 340));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final map = FakeMap();
      await tester.pumpWidget(mapPage(map, brightness: brightness, textScale: 2.5));
      await showMap(tester);
      map.spec!.onReady(map.port);
      map.spec!.onTileResult(false);
      await tester.pump();
      expect(key('map-status'), findsOneWidget);
      expect(key('map-retry'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('cart data disappears on session invalidation and does not revive', (tester) async {
    final cart = FakeCart();
    final session = FakeLocationSession();
    final orders = UnusedOrderRepository();
    addTearDown(session.close);
    Widget page() => MaterialApp(home: CartScreen(repository: cart,
      orderRepository: orders, locationSession: session));
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(find.text('Headphones'), findsOneWidget);
    session.end();
    await tester.pumpAndSettle();
    expect(find.text('Headphones'), findsNothing);
    expect(find.text('Your session has ended. Sign in again.'), findsOneWidget);
    session.current = true;
    await tester.pumpWidget(page());
    expect(find.text('Headphones'), findsNothing);
    expect(cart.loads, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('late cart mutation after logout does not reload or show success', (tester) async {
    final cart = FakeCart()..pendingWrite = Completer<void>();
    final session = FakeLocationSession();
    addTearDown(session.close);
    await tester.pumpWidget(MaterialApp(home: CartScreen(repository: cart,
      orderRepository: UnusedOrderRepository(), locationSession: session)));
    await tester.pumpAndSettle();
    await tapVisible(tester, control('increase'));
    await tester.pump();
    session.end();
    await tester.pump();
    cart.pendingWrite!.complete();
    await tester.pumpAndSettle();
    expect(cart.loads, 1);
    expect(find.text('Quantity updated'), findsNothing);
    expect(find.text('Headphones'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('address review cannot inherit new account or show late lookup', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final old = FakeLocationSession();
    final next = FakeLocationSession();
    final geocoder = FakeAddressGeocoder();
    addTearDown(old.close);
    addTearDown(next.close);
    Widget page(FakeLocationSession session, DeliveryCoordinate coordinate) =>
      MaterialApp(home: DeliveryAddressReviewScreen(coordinate: coordinate,
        session: session, initial: DeliveryAddressDraft.tryCreate('Old City', 'Old Street'),
        geocoder: geocoder, debounce: Duration.zero, minimumInterval: Duration.zero));
    await tester.pumpWidget(page(old, pin(31, 72)));
    await tapVisible(tester, key('address-lookup'));
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(geocoder.calls.length, 1);
    await tester.pumpWidget(page(next, pin(32, 73)));
    geocoder.finish([DeliveryAddressDraft.tryCreate('Late City','Late Street')!]);
    await tester.pumpAndSettle();
    expect(key('address-city'), findsNothing);
    expect(find.text('Late City'), findsNothing);
    expect(find.text('Your session has ended. Sign in again.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('settings map preview uses original account scope', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final session = FakeLocationSession();
    addTearDown(session.close);
    final map = FakeMap();
    await tester.pumpWidget(MaterialApp(home: MapPreviewScreen(
      session: session, config: configured(), surfaceBuilder: map.build)));
    await showMap(tester);
    final old = map.spec!;
    old.onReady(map.port);
    old.onTileResult(true);
    await tester.pump();
    session.end();
    await tester.pumpAndSettle();
    expect(find.byType(DeliveryMap), findsNothing);
    expect(find.text('Your session has ended. Sign in again.'), findsOneWidget);
    old.onTileResult(false);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('diagnostic GPS route cannot be rebound to another account', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final old = FakeLocationSession(), next = FakeLocationSession();
    final platform = FakeLocationPlatform();
    addTearDown(old.close);
    addTearDown(next.close);
    addTearDown(platform.close);
    Widget page(FakeLocationSession session) => MaterialApp(
      home: DeviceLocationScreen(platform: platform, session: session));
    await tester.pumpWidget(page(old));
    await tapVisible(tester, key('device-acquire'));
    await tester.pump();
    expect(platform.samples.length, 1);
    await tester.pumpWidget(page(next));
    await tester.pumpAndSettle();
    expect(platform.cancellations, 1);
    expect(key('device-acquire'), findsNothing);
    expect(find.text('Your session has ended. Sign in again to use location.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
