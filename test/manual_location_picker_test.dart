// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/screens/location_picker_preview_screen.dart';
import 'package:shopease/screens/manual_location_picker_screen.dart';
import 'package:shopease/models/delivery_location.dart';
import 'package:shopease/services/map_provider.dart';
import 'package:shopease/widgets/map_surface.dart';
import 'package:shopease/widgets/settings_section.dart';
import 'package:shopease/theme/app_theme.dart';
import 'manual_pin_selection_test.dart' show configured, pin;
import 'map_preview_test.dart' show FakeMap, key, open, demo, tapVisible;

bool confirmEnabled(WidgetTester tester) =>
    tester.widget<FilledButton>(key('picker-confirm')).onPressed != null;

Future<void> ready(WidgetTester tester, FakeMap fake) async {
  expect(fake.spec, isNotNull, reason: 'Map must be opened before readiness is simulated.');
  fake.spec!.onReady(fake.port);
  fake.spec!.onTileResult(true);
  await tester.pump();
}

Future<void> choose(WidgetTester tester) async {
  await tapVisible(tester, key('preview-choose-pin'));
  await tester.pumpAndSettle();
  await open(tester);
}

void main() {
  testWidgets('preview confirms a pin after deliberate tap; edit cancel and back retain it', (tester) async {
    final fake = FakeMap();
    await tester.pumpWidget(MaterialApp(home: LocationPickerPreviewScreen(
      config: demo(), surfaceBuilder: fake.build)));
    expect(fake.builds, 0);
    await choose(tester);
    expect(confirmEnabled(tester), isFalse);
    fake.spec!.onPinTap!(pin(31, 73));
    await tester.pump();
    expect(confirmEnabled(tester), isFalse);
    await ready(tester, fake);
    expect(confirmEnabled(tester), isFalse);
    fake.spec!.onPinTap!(pin(31, 73));
    await tester.pump();
    expect(fake.spec!.selectedPin, pin(31, 73));
    fake.spec!.onPinTap!(pin(32, 74));
    await tester.pump();
    expect(fake.spec!.selectedPin, pin(32, 74));
    expect(confirmEnabled(tester), isTrue);
    await tapVisible(tester, key('picker-confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Latitude: 32.000000'), findsOneWidget);
    expect(find.text('Practice pin'), findsOneWidget);

    await choose(tester);
    expect(fake.spec!.initialViewport.latitude, 32);
    expect(fake.spec!.selectedPin, pin(32, 74));
    await ready(tester, fake);
    fake.spec!.onPinTap!(pin(33, 75));
    await tester.pump();
    await tapVisible(tester, key('picker-cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Latitude: 32.000000'), findsOneWidget);

    await choose(tester);
    await ready(tester, fake);
    fake.spec!.onPinTap!(pin(34, 76));
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Latitude: 32.000000'), findsOneWidget);
    await tapVisible(tester, key('preview-clear-pin'));
    await tester.pumpAndSettle();
    expect(find.text('No pin selected'), findsOneWidget);
  });

  testWidgets('pan is not selection; center control selects and retry rejects stale taps', (tester) async {
    final fake = FakeMap();
    await tester.pumpWidget(MaterialApp(home: ManualLocationPickerScreen(
      config: configured(), surfaceBuilder: fake.build)));
    await open(tester);
    await ready(tester, fake);
    final old = fake.spec!;
    old.onViewportChanged(const MapViewport(30, 72, 15));
    await tester.pump();
    expect(confirmEnabled(tester), isFalse);
    await tapVisible(tester, key('map-use-center'));
    await tester.pump();
    expect(fake.spec!.selectedPin, pin(30, 72));
    old.onTileResult(false);
    await tester.pump();
    expect(confirmEnabled(tester), isFalse);
    await tapVisible(tester, key('map-retry'));
    await tester.pump();
    old.onReady(fake.port);
    old.onTileResult(true);
    old.onPinTap!(pin(0, 0));
    await tester.pump();
    expect(confirmEnabled(tester), isFalse);
    expect(fake.spec!.selectedPin, pin(30, 72));
    await ready(tester, fake);
    expect(confirmEnabled(tester), isTrue);
    await tapVisible(tester, key('picker-clear'));
    await tester.pump();
    expect(confirmEnabled(tester), isFalse);
    expect(fake.spec!.selectedPin, isNull);
  });

  testWidgets('typed delivery launcher only returns confirmed configured pin', (tester) async {
    final fake = FakeMap();
    final results = <DeliveryLocation?>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
      TextButton(onPressed: () async {
        results.add(await pickDeliveryLocation(context, config: demo(), surfaceBuilder: fake.build));
        if (!context.mounted) return;
        results.add(await pickDeliveryLocation(context, config: configured(), surfaceBuilder: fake.build));
      }, child: const Text('Select'))))));
    await tapVisible(tester, find.text('Select'));
    await tester.pumpAndSettle();
    expect(results, [null]);
    await open(tester);
    await ready(tester, fake);
    fake.spec!.onPinTap!(pin(31, 73));
    await tester.pump();
    await tapVisible(tester, key('picker-confirm'));
    await tester.pumpAndSettle();
    expect(results[1], isA<DeliveryLocation>());
    expect(results[1]!.coordinate, pin(31, 73));
  });

  testWidgets('disabled setup remains offline; settings route reachable', (tester) async {
    final fake = FakeMap();
    await tester.pumpWidget(MaterialApp(home: LocationPickerPreviewScreen(
      config: MapProviderConfig.resolve(mode: 'disabled'), surfaceBuilder: fake.build)));
    expect(tester.widget<FilledButton>(key('preview-choose-pin')).onPressed, isNull);
    expect(fake.builds, 0);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: SettingsSection(enabled: true, onLogout: () async {})))));
    await tapVisible(tester, key('settings-location-picker'));
    await tester.pumpAndSettle();
    expect(find.byType(LocationPickerPreviewScreen), findsOneWidget);
    expect(find.byType(RasterMapSurface), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(key('settings-logout'), findsOneWidget);
  });

  testWidgets('compact dark mode retains preview and accessible controls', (tester) async {
    final fake = FakeMap();
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: AppTheme.build(Brightness.dark),
      home: ManualLocationPickerScreen(config: demo(), surfaceBuilder: fake.build)));
    await open(tester);
    await ready(tester, fake);
    fake.spec!.onPinTap!(pin(31, 73));
    await tester.pump();
    await tester.ensureVisible(key('picker-confirm'));
    expect(confirmEnabled(tester), isTrue);
    expect(find.text('Latitude: 31.000000'), findsOneWidget);
    expect(Theme.of(tester.element(key('picker-confirm'))).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);
    // Rotation switches the layout axis without invalidating the draft or consent.
    await tester.binding.setSurfaceSize(const Size(568, 320));
    await tester.pumpAndSettle();
    await tester.ensureVisible(key('picker-confirm'));
    expect(fake.spec!.selectedPin, pin(31, 73));
    expect(confirmEnabled(tester), isTrue);
    expect(key('map-open'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(const Size(320, 568));
    await tester.pumpAndSettle();
    expect(confirmEnabled(tester), isTrue);
  });

  testWidgets('configuration change clears stale draft and revokes consent', (tester) async {
    final fake = FakeMap();
    Widget page(MapProviderConfig config) => MaterialApp(home:
      ManualLocationPickerScreen(config: config, surfaceBuilder: fake.build));
    await tester.pumpWidget(page(demo()));
    await open(tester);
    await ready(tester, fake);
    final old = fake.spec!;
    old.onPinTap!(pin(31, 73));
    await tester.pump();
    expect(confirmEnabled(tester), isTrue);
    await tester.pumpWidget(page(configured()));
    expect(find.text('No pin selected'), findsOneWidget);
    expect(confirmEnabled(tester), isFalse);
    old.onPinTap!(pin(32, 74));
    await tester.pump();
    expect(find.text('No pin selected'), findsOneWidget);
    expect(key('map-open'), findsOneWidget);
  });
}
