// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/device_location_fix.dart';
import 'package:shopease/models/delivery_address_draft.dart';
import 'package:shopease/screens/location_picker_preview_screen.dart';
import 'package:shopease/screens/manual_location_picker_screen.dart';
import 'package:shopease/screens/delivery_address_review_screen.dart';
import 'package:shopease/services/device_location_platform.dart';
import 'package:shopease/services/map_provider.dart';
import 'package:shopease/theme/app_theme.dart';
import 'device_location_fix_test.dart' show now, sample;
import 'manual_pin_selection_test.dart' show configured, pin;
import 'map_preview_test.dart' show FakeMap, key, open, demo, tapVisible;
import 'manual_location_picker_test.dart' show ready;
import 'support/fake_address_geocoder.dart';
import 'support/fake_device_location.dart';

Future<void> press(WidgetTester tester, String id) async {
  await tapVisible(tester, key(id));
  await tester.pump();
}

void main() {
  late FakeMap map;
  late FakeLocationPlatform platform;
  late FakeLocationSession session;
  late FakeAddressGeocoder geocoder;

  setUp(() {
    map = FakeMap();
    platform = FakeLocationPlatform();
    session = FakeLocationSession();
    geocoder = FakeAddressGeocoder();
  });

  tearDown(() async {
    await platform.close();
    await session.close();
  });

  Future<void> page(WidgetTester tester, {MapProviderConfig? config,
    Brightness brightness = Brightness.light}) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(MaterialApp(theme:AppTheme.build(brightness),
      home:ManualLocationPickerScreen(config:config ?? configured(),
        surfaceBuilder:map.build, session:session, platform:platform, geocoder:geocoder,
        now: () => now)));
    if ((config ?? configured()).available) {
      await open(tester);
      await ready(tester,map);
    }
  }

  testWidgets('configured GPS action recenters, labels approximate, manual tap clears accuracy', (tester) async {
    platform.precision = DevicePrecision.approximate;
    await page(tester);
    expect(platform.calls,isEmpty);
    await press(tester,'picker-current-location');
    await tester.pump();
    expect(platform.samples.length,1);
    platform.latest.add(sample(accuracy:250));
    await tester.pumpAndSettle();
    expect(map.spec!.selectedPin,pin(31.123456789,73.87654321));
    expect(map.port.moves.last.latitude,31.123456789);
    expect(map.port.moves.last.longitude,73.87654321);
    expect(map.port.moves.last.zoom,13);
    expect(find.text('Approximate device location'),findsOneWidget);
    expect(key('picker-gps-accuracy'),findsOneWidget);
    map.spec!.onPinTap!(pin(32,74));
    await tester.pump();
    expect(key('picker-gps-accuracy'),findsNothing);
    expect(map.spec!.selectedPin,pin(32,74));
    expect(map.port.moves.length,1);
    expect(geocoder.calls,isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('manual selection during GPS cancels old request and wins', (tester) async {
    await page(tester);
    await press(tester,'picker-current-location');
    await tester.pump();
    map.spec!.onPinTap!(pin(32,74));
    await tester.pump();
    platform.latest.add(sample());
    await tester.pumpAndSettle();
    expect(map.spec!.selectedPin,pin(32,74));
    expect(map.port.moves,isEmpty);
    expect(platform.cancellations,1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('public demo and disabled mode never expose GPS or geocoding', (tester) async {
    await page(tester,config:demo());
    expect(key('picker-current-location'),findsNothing);
    expect(key('picker-review-address'),findsNothing);
    map.spec!.onPinTap!(pin(31,73));
    await tester.pump();
    expect(map.spec!.selectedPin,pin(31,73));
    await tester.pumpWidget(const SizedBox());
    await page(tester,config:MapProviderConfig.resolve(mode:'disabled'));
    expect(key('picker-current-location'),findsNothing);
    expect(key('picker-review-address'),findsNothing);
    expect(platform.calls,isEmpty);
    expect(geocoder.calls,isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('permission denial leaves manual pin selectable; session ends clears map', (tester) async {
    platform.permission = platform.requested = DevicePermission.denied;
    await page(tester);
    await press(tester,'picker-current-location');
    await tester.pumpAndSettle();
    expect(key('picker-app-settings'),findsOneWidget);
    map.spec!.onPinTap!(pin(32,74));
    await tester.pump();
    expect(map.spec!.selectedPin,pin(32,74));
    session.end();
    await tester.pumpAndSettle();
    expect(find.text('Your session has ended.'),findsOneWidget);
    expect(key('picker-confirm'),findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('review address is optional; explicit text returns with confirmed preview', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(MaterialApp(home:LocationPickerPreviewScreen(
      config:configured(),surfaceBuilder:map.build,session:session,platform:platform,geocoder:geocoder)));
    await press(tester,'preview-choose-pin');
    await tester.pumpAndSettle();
    await open(tester);
    await ready(tester,map);
    map.spec!.onPinTap!(pin(31,73));
    await tester.pump();
    await press(tester,'picker-review-address');
    await tester.pumpAndSettle();
    expect(find.byType(DeliveryAddressReviewScreen),findsOneWidget);
    expect(geocoder.calls,isEmpty);
    await tester.enterText(key('address-city'),'Reviewed City');
    await tester.enterText(key('address-street'),'Reviewed House and Street');
    await press(tester,'address-confirm');
    await tester.pumpAndSettle();
    await press(tester,'picker-confirm');
    await tester.pumpAndSettle();
    expect(find.text('Reviewed City'),findsOneWidget);
    expect(find.text('Reviewed House and Street'),findsOneWidget);
    expect(find.text('Latitude: 31.000000'),findsOneWidget);
    expect(geocoder.calls,isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('native suggestions do not overwrite typed fields until explicit choice', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(MaterialApp(home:DeliveryAddressReviewScreen(
      coordinate:pin(31,73),session:session,geocoder:geocoder,
      initial:DeliveryAddressDraft.tryCreate('My City','My Road'),
      debounce:Duration.zero,minimumInterval:Duration.zero)));
    await press(tester,'address-lookup');
    await tester.pump(const Duration(milliseconds: 1));
    expect(geocoder.calls,[pin(31,73)]);
    geocoder.finish([DeliveryAddressDraft.tryCreate('Suggested City','Suggested Road')!,
      DeliveryAddressDraft.tryCreate('Other City','Other Road')!]);
    await tester.pumpAndSettle();
    String field(String id) => tester.widget<TextFormField>(key(id)).controller!.text;
    expect(field('address-city'),'My City');
    expect(field('address-street'),'My Road');
    expect(find.textContaining('Multiple possible addresses'),findsOneWidget);
    await tapVisible(tester, find.text('Use suggestion').first);
    await tester.pumpAndSettle();
    expect(field('address-city'),'Suggested City');
    expect(field('address-street'),'Suggested Road');
    await tester.enterText(key('address-street'),'Corrected House 5');
    expect(field('address-street'),'Corrected House 5');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('compact themed picker and landscape retain map candidate', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320,568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await page(tester,brightness:Brightness.dark);
    map.spec!.onPinTap!(pin(31,73));
    await tester.pump();
    await tester.ensureVisible(key('picker-confirm'));
    expect(Theme.of(tester.element(key('picker-confirm'))).brightness,Brightness.dark);
    await tester.binding.setSurfaceSize(const Size(568,320));
    await tester.pumpAndSettle();
    expect(map.spec!.selectedPin,pin(31,73));
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
