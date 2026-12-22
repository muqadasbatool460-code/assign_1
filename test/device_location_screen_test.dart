// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/device_location_fix.dart';
import 'package:shopease/screens/device_location_screen.dart';
import 'package:shopease/screens/location_picker_preview_screen.dart';
import 'package:shopease/services/device_location_platform.dart';
import 'package:shopease/services/map_provider.dart';
import 'package:shopease/theme/app_theme.dart';
import 'package:shopease/widgets/settings_section.dart';
import 'device_location_fix_test.dart' show now, sample;
import 'support/fake_device_location.dart';

Finder key(String id) => find.byKey(ValueKey(id));

void main() {
  late FakeLocationPlatform platform;
  late FakeLocationSession session;

  setUp(() {
    platform = FakeLocationPlatform();
    session = FakeLocationSession();
  });

  tearDown(() async {
    await platform.close();
    await session.close();
  });

  Future<void> mountPage(WidgetTester tester, {Brightness brightness = Brightness.light,
    bool pushRoute = false}) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    Widget page() => DeviceLocationScreen(platform: platform, session: session,
      now: () => now, mapConfig: MapProviderConfig.resolve(mode: 'disabled'));
    await tester.pumpWidget(MaterialApp(theme: AppTheme.build(brightness),
      home: pushRoute ? Scaffold(body: Builder(builder: (context) => TextButton(
        child: const Text('Open location'),
        onPressed: () => Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => page())),
      ))) : page()));
    if (pushRoute) {
      await tester.tap(find.text('Open location'));
      await tester.pumpAndSettle();
    }
  }

  Future<void> press(WidgetTester tester, String id) async {
    await tester.ensureVisible(key(id));
    await tester.tap(key(id));
    await tester.pump();
  }

  testWidgets('no prompt on entry; approximate device sample and clear', (tester) async {
    platform.precision = DevicePrecision.approximate;
    await mountPage(tester);
    expect(platform.calls, isEmpty);
    await press(tester, 'device-acquire');
    await tester.pump();
    expect(platform.samples.length, 1);
    platform.latest.add(sample(accuracy: 250));
    await tester.pumpAndSettle();
    expect(find.text('Approximate location permission'), findsOneWidget);
    expect(find.text('Estimated horizontal accuracy: ±250.0 m'), findsOneWidget);
    expect(find.text('Device location sample'), findsOneWidget);
    expect(key('device-refinement'), findsOneWidget);
    expect(platform.cancellations, 1);
    await press(tester, 'device-clear');
    expect(find.text('Device location sample'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('denied, blocked and settings recovery do not request on resume', (tester) async {
    platform.permission = DevicePermission.denied;
    platform.requested = DevicePermission.deniedForever;
    await mountPage(tester);
    await press(tester, 'device-acquire');
    await tester.pumpAndSettle();
    expect(find.textContaining('permission is blocked'), findsOneWidget);
    expect(key('device-app-settings'), findsOneWidget);
    await press(tester, 'device-app-settings');
    await tester.pumpAndSettle();
    expect(platform.calls.last, 'appSettings');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(platform.samples, isEmpty);
    expect(platform.calls.where((call) => call == 'request').length, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('service disabled offers settings and never prompts', (tester) async {
    platform.enabled = false;
    await mountPage(tester);
    await press(tester, 'device-acquire');
    await tester.pumpAndSettle();
    expect(find.textContaining('Device location is turned off'), findsOneWidget);
    await press(tester, 'device-location-settings');
    await tester.pumpAndSettle();
    expect(platform.calls, ['service','locationSettings']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('manual fallback cancels ongoing sample and never seeds the map', (tester) async {
    await mountPage(tester);
    await press(tester, 'device-acquire');
    await tester.pump();
    expect(platform.samples.length, 1);
    await press(tester, 'device-manual');
    await tester.pumpAndSettle();
    expect(find.byType(LocationPickerPreviewScreen), findsOneWidget);
    expect(find.text('No pin selected'), findsOneWidget);
    expect(platform.cancellations, 1);
    platform.latest.add(sample());
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Device location sample'), findsNothing);
    expect(platform.samples.length, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('back navigation promptly cancels and clears the pending sample', (tester) async {
    await mountPage(tester, pushRoute: true);
    await press(tester, 'device-acquire');
    await tester.pump();
    expect(platform.samples.length, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(platform.cancellations, 1);
    platform.latest.add(sample());
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Open location'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('session end clears a displayed fix and disables acquisition', (tester) async {
    await mountPage(tester);
    await press(tester, 'device-acquire');
    await tester.pump();
    platform.latest.add(sample());
    await tester.pumpAndSettle();
    expect(find.text('Device location sample'), findsOneWidget);
    session.end();
    await tester.pumpAndSettle();
    expect(find.text('Device location sample'), findsNothing);
    expect(find.textContaining('session has ended'), findsOneWidget);
    expect(tester.widget<FilledButton>(key('device-acquire')).onPressed, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('compact dark and landscape layout; unsupported devices remain offline', (tester) async {
    platform.supported = false;
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await mountPage(tester, brightness: Brightness.dark);
    expect(find.textContaining('Device location is unavailable'), findsOneWidget);
    expect(tester.widget<FilledButton>(key('device-acquire')).onPressed, isNull);
    expect(Theme.of(tester.element(key('device-status'))).brightness, Brightness.dark);
    await tester.binding.setSurfaceSize(const Size(568, 320));
    await tester.pumpAndSettle();
    await tester.ensureVisible(key('device-manual'));
    expect(tester.takeException(), isNull);
    expect(platform.calls, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('settings includes both independent map routes and device location', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: SettingsSection(enabled: true, onLogout: () async {})))));
    expect(key('settings-map-preview'), findsOneWidget);
    expect(key('settings-location-picker'), findsOneWidget);
    await tester.ensureVisible(key('settings-device-location'));
    expect(key('settings-device-location'), findsOneWidget);
    expect(key('settings-logout'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
