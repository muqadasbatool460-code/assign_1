import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/order_history.dart';
import 'package:shopease/screens/main_navigation_host.dart';
import 'package:shopease/screens/order_detail_screen.dart';
import 'package:shopease/screens/order_destination_map_screen.dart';
import 'package:shopease/screens/orders_screen.dart';
import 'package:shopease/services/map_provider.dart';
import 'package:shopease/theme/app_theme.dart';
import 'package:shopease/widgets/delivery_map.dart';
import 'map_preview_test.dart' show FakeMap, tapVisible;
import 'order_history_test.dart' show savedData;
import 'order_historical_location_test.dart' show manual, dataWithPin, parse;
import 'orders_screen_test.dart' show HistoryFake;
import 'support/fake_device_location.dart';

MapProviderConfig approved() => MapProviderConfig.resolve(mode: 'configured',
  approved: true, tileUrl: 'https://tiles.example.org/{z}/{x}/{y}.png',
  attribution: 'Example tiles', attributionUrl: 'https://tiles.example.org/license');

Finder key(String id) => find.byKey(ValueKey(id));

Widget detail(FakeMap map, {SavedOrder? order, MapProviderConfig? config,
  FakeLocationSession? session, Future<bool> Function(Uri)? launcher,
  Brightness brightness = Brightness.light}) => MaterialApp(
    theme: AppTheme.build(brightness),
    home: OrderDetailScreen(order: order ?? parse(dataWithPin(manual)),
      locationSession: session, mapConfig: config ?? approved(),
      surfaceBuilder: map.build, openMaps: launcher ?? (_) async => true));

Future<void> tapDetail(WidgetTester tester, String id) async {
  await tester.scrollUntilVisible(key(id), 120,
    scrollable: find.byType(Scrollable).first);
  await tester.pump();
  await tapVisible(tester, key(id));
  await tester.pumpAndSettle();
}

Future<void> openMapRoute(WidgetTester tester) async {
  await tapDetail(tester, 'order-view-map');
  expect(find.byType(OrderDestinationMapScreen), findsOneWidget);
}

Future<void> consentMap(WidgetTester tester) async {
  await tapVisible(tester, key('map-open'));
  await tester.pump();
}

void main() {
  testWidgets('old and corrupt orders have text fallback and no map actions', (tester) async {
    final map = FakeMap();
    for (final order in [parse(savedData()), parse(dataWithPin(null))]) {
      await tester.pumpWidget(detail(map, order: order));
      await tester.scrollUntilVisible(find.text('Delivery location'), 120);
      expect(find.text(order.hasUnusableDeliveryLocation
        ? 'The saved pin could not be read. Use the original delivery address above.'
        : 'No map pin was saved for this order. Use the original delivery address above.'),
        findsOneWidget);
      expect(find.text('House 1'), findsOneWidget);
      expect(key('order-view-map'), findsNothing);
      expect(key('order-open-maps'), findsNothing);
      expect(map.builds, 0);
    }
  });

  testWidgets('history and map route require consent before creating a surface', (tester) async {
    final map = FakeMap();
    await tester.pumpWidget(detail(map));
    await openMapRoute(tester);
    expect(find.text('House 1, Lahore'), findsOneWidget);
    expect(find.text('Saved order pin'), findsOneWidget);
    expect(map.builds, 0);
    expect(find.textContaining('approved map provider'), findsOneWidget);
    await consentMap(tester);
    final spec = map.spec!;
    expect(spec.initialViewport.latitude, manual['latitude']);
    expect(spec.initialViewport.longitude, manual['longitude']);
    expect(spec.initialViewport.zoom, 15);
    expect(spec.selectedPin, parse(dataWithPin(manual)).delivery.deliveryLocation!.coordinate);
    expect(spec.onPinTap, isNull);
    expect(key('map-use-center'), findsNothing);
    spec.onReady(map.port);
    spec.onTileResult(true);
    await tester.pump();
    expect(find.text('Map ready'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(OrderDetailScreen), findsOneWidget);
  });

  testWidgets('read-only map recenters exactly and retries with address fallback', (tester) async {
    final map = FakeMap();
    await tester.pumpWidget(detail(map));
    await openMapRoute(tester);
    await consentMap(tester);
    final old = map.spec!;
    old.onReady(map.port);
    old.onViewportChanged(const MapViewport(30, 70, 12));
    old.onTileResult(false);
    await tester.pump();
    expect(find.text('House 1, Lahore'), findsOneWidget);
    expect(key('map-retry'), findsOneWidget);
    await tapVisible(tester, key('map-reset'));
    expect(map.port.moves.last.latitude, manual['latitude']);
    expect(map.port.moves.last.longitude, manual['longitude']);
    // The real controller reports camera movement; simulate its feedback,
    // then pan away before retry to verify that retry preserves the camera.
    old.onViewportChanged(map.port.moves.last);
    old.onViewportChanged(const MapViewport(30, 70, 12));
    await tapVisible(tester, key('map-retry'));
    await tester.pump();
    expect(map.spec!.initialViewport.latitude, 30);
    expect(map.spec!.selectedPin, old.selectedPin);
    old.onTileResult(true);
    await tester.pump();
    expect(find.text('Loading map…'), findsOneWidget);
    map.spec!.onTileResult(true);
    await tester.pump();
    expect(find.text('Map ready'), findsOneWidget);
  });

  testWidgets('disabled and classroom provider never render a private history map', (tester) async {
    final map = FakeMap();
    for (final mode in ['disabled', 'demo', 'configured']) {
      final config = MapProviderConfig.resolve(mode: mode);
      await tester.pumpWidget(detail(map, config: config));
      await tester.scrollUntilVisible(key('order-open-maps'), 120);
      expect(key('order-view-map'), findsNothing);
      expect(find.text('Saved order pin'), findsOneWidget);
      expect(map.builds, 0);
    }
    // Defense in depth: even a directly constructed historical map cannot
    // send the pin or camera to the classroom map provider.
    final coordinate = parse(dataWithPin(manual)).delivery.deliveryLocation!.coordinate;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: DeliveryMap(
      config: MapProviderConfig.resolve(mode: 'demo'), historicalDestination: coordinate,
      surfaceBuilder: map.build))));
    expect(key('map-open'), findsNothing);
    expect(find.text('Map unavailable'), findsOneWidget);
    expect(map.builds, 0);
  });

  testWidgets('provider or destination change forgets historical tile consent', (tester) async {
    final map = FakeMap();
    final pin = parse(dataWithPin(manual)).delivery.deliveryLocation!.coordinate;
    Widget page(MapProviderConfig config, SavedOrder order) => MaterialApp(
      home: Scaffold(body: DeliveryMap(config: config, surfaceBuilder: map.build,
        historicalDestination: order.delivery.deliveryLocation!.coordinate)));
    await tester.pumpWidget(page(approved(), parse(dataWithPin(manual))));
    await consentMap(tester);
    final previous = map.spec!;
    previous.onTileResult(true);
    await tester.pump();
    final other = parse(dataWithPin({...manual, 'latitude': 30.1}));
    await tester.pumpWidget(page(approved(), other));
    expect(key('map-open'), findsOneWidget);
    previous.onTileResult(false);
    await consentMap(tester);
    expect(map.spec!.initialViewport.latitude, 30.1);
    expect(map.spec!.selectedPin, isNot(pin));
    map.spec!.onTileResult(true);
    await tester.pump();
    await tester.pumpWidget(page(MapProviderConfig.resolve(mode: 'demo'), other));
    expect(find.text('Map unavailable'), findsOneWidget);
    expect(key('map-open'), findsNothing);
  });

  testWidgets('external maps cancel sends nothing; confirm sends exact destination only', (tester) async {
    final map = FakeMap();
    final calls = <Uri>[];
    await tester.pumpWidget(detail(map, config: MapProviderConfig.resolve(mode: 'disabled'),
      launcher: (uri) async { calls.add(uri); return true; }));
    await tapDetail(tester, 'order-open-maps');
    expect(find.text('Open in Google Maps?'), findsOneWidget);
    expect(calls, isEmpty);
    await tapVisible(tester, find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tapDetail(tester, 'order-open-maps');
    await tapVisible(tester, key('order-confirm-external-map'));
    await tester.pumpAndSettle();
    expect(calls.single.queryParameters, {
      'api': '1', 'query': '31.123456789,72.987654321',
    });
    expect(map.builds, 0);
    expect(find.byType(OrderDetailScreen), findsOneWidget);
  });

  testWidgets('external failure and exception keep details and show generic retryable message', (tester) async {
    final map = FakeMap();
    var calls = 0;
    await tester.pumpWidget(detail(map, launcher: (_) async {
      calls++;
      if (calls == 2) throw StateError('private URL must not appear');
      return false;
    }));
    for (var i = 0; i < 2; i++) {
      await tapDetail(tester, 'order-open-maps');
      await tapVisible(tester, key('order-confirm-external-map'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not open Maps'), findsOneWidget);
      expect(find.textContaining('private URL'), findsNothing);
      expect(key('order-open-maps'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }
    expect(calls, 2);
  });

  testWidgets('external launch is single-flight and late failure after logout is ignored', (tester) async {
    final session = FakeLocationSession();
    addTearDown(session.close);
    final result = Completer<bool>();
    var calls = 0;
    await tester.pumpWidget(detail(FakeMap(), session: session,
      launcher: (_) { calls++; return result.future; }));
    await tapDetail(tester, 'order-open-maps');
    await tapVisible(tester, key('order-confirm-external-map'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(tester.widget<TextButton>(key('order-open-maps')).onPressed, isNull);
    session.end();
    await tester.pumpAndSettle();
    result.complete(false);
    await tester.pumpAndSettle();
    expect(find.text('Your session has ended. Sign in again.'), findsOneWidget);
    expect(key('order-open-maps'), findsNothing);
    expect(find.textContaining('Could not open Maps'), findsNothing);
  });

  testWidgets('logout during consent prevents external launch and hides private details', (tester) async {
    final session = FakeLocationSession();
    addTearDown(session.close);
    var calls = 0;
    await tester.pumpWidget(detail(FakeMap(), session: session,
      launcher: (_) async { calls++; return true; }));
    await tapDetail(tester, 'order-open-maps');
    session.end();
    await tester.pumpAndSettle();
    await tapVisible(tester, key('order-confirm-external-map'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.text('House 1'), findsNothing);
    expect(find.text('Your session has ended. Sign in again.'), findsOneWidget);
  });

  testWidgets('session invalidation disposes map and ignores stale callbacks', (tester) async {
    final map = FakeMap();
    final session = FakeLocationSession();
    addTearDown(session.close);
    await tester.pumpWidget(detail(map, session: session));
    await openMapRoute(tester);
    await consentMap(tester);
    final old = map.spec!;
    session.end();
    await tester.pumpAndSettle();
    expect(find.byType(DeliveryMap), findsNothing);
    expect(find.text('House 1, Lahore'), findsNothing);
    old.onReady(map.port);
    old.onTileResult(true);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('House 1'), findsNothing);
    expect(find.text('Your session has ended. Sign in again.'), findsOneWidget);
  });

  testWidgets('Orders tab retains historical details and becomes inaccessible on logout', (tester) async {
    final repo = HistoryFake();
    final session = FakeLocationSession();
    addTearDown(repo.events.close);
    addTearDown(session.close);
    final controller = ValueNotifier<int>(2);
    await tester.pumpWidget(MaterialApp(home: MainNavigationHost(
      controller: controller, appBar: AppBar(title: const Text('ShopEase')),
      home: const Text('Home content'), profile: const Text('Profile content'),
      orders: OrdersScreen(repository: repo, locationSession: session))));
    await tester.pump();
    repo.events.add(OrderHistory([parse(dataWithPin(manual))]));
    await tester.pumpAndSettle();
    await tapVisible(tester, key('order-historical'));
    await tester.pumpAndSettle();
    expect(find.text('House 1'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(controller.value, 2);
    expect(key('order-historical'), findsOneWidget);
    session.end();
    await tester.pumpAndSettle();
    expect(key('order-historical'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('dark narrow history and map fallback remain usable', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final map = FakeMap();
    await tester.pumpWidget(detail(map, brightness: Brightness.dark));
    await openMapRoute(tester);
    expect(find.text('House 1, Lahore'), findsOneWidget);
    await consentMap(tester);
    map.spec!.onReady(map.port);
    map.spec!.onTileResult(false);
    await tester.pump();
    expect(Theme.of(tester.element(key('map-status'))).brightness, Brightness.dark);
    expect(key('map-retry'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
