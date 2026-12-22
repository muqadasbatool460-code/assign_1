// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/screens/map_preview_screen.dart';
import 'package:shopease/services/map_provider.dart';
import 'package:shopease/theme/app_theme.dart';
import 'package:shopease/widgets/delivery_map.dart';
import 'package:shopease/widgets/map_surface.dart';
import 'package:shopease/widgets/settings_section.dart';

class FakePort implements MapControllerPort {
  final List<MapViewport> moves = [];
  @override
  void move(MapViewport viewport) => moves.add(viewport);
}

class FakeMap {
  MapSurfaceSpec? spec;
  int builds = 0;
  final port = FakePort();
  Widget build(BuildContext context, MapSurfaceSpec next) {
    spec = next;
    builds++;
    return const ColoredBox(color: Colors.blueGrey);
  }
}

Finder key(String id) => find.byKey(ValueKey(id));

Widget page(FakeMap fake, MapProviderConfig config, {
  Brightness brightness = Brightness.light,
  Duration timeout = const Duration(seconds: 15),
  Future<bool> Function(Uri)? onAttribution,
}) => MaterialApp(theme: AppTheme.build(brightness),
  home: Scaffold(body: DeliveryMap(
    config: config, surfaceBuilder: fake.build, loadTimeout: timeout,
    openAttribution: onAttribution ?? (_) async => true,
  )));

MapProviderConfig demo() => MapProviderConfig.resolve(mode: 'demo');

Future<void> tapVisible(WidgetTester tester, Finder target) async {
  // ensureVisible changes the scroll offset; lay out that frame before hit testing.
  await tester.pump();
  if (target.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(target);
    await tester.pump();
  }
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
}

Future<void> open(WidgetTester tester) async {
  await tapVisible(tester, key('map-open'));
  await tester.pump();
}

void main() {
  testWidgets('disabled or invalid provider never constructs a map', (tester) async {
    final fake = FakeMap();
    for (final mode in ['disabled', 'invalid', 'configured']) {
      await tester.pumpWidget(page(fake, MapProviderConfig.resolve(mode: mode)));
      expect(find.text('Map unavailable'), findsOneWidget);
      expect(key('map-open'), findsNothing);
      expect(fake.builds, 0);
    }
  });

  testWidgets('consent gates tile rendering, camera readiness is not tile success', (tester) async {
    final fake = FakeMap();
    await tester.pumpWidget(page(fake, demo()));
    expect(fake.builds, 0);
    await open(tester);
    expect(fake.spec, isNotNull);
    expect(find.text('Loading map…'), findsOneWidget);
    expect(tester.widget<IconButton>(key('map-zoom-in')).onPressed, isNull);
    fake.spec!.onReady(fake.port);
    await tester.pump();
    expect(find.text('Loading map…'), findsOneWidget);
    fake.spec!.onTileResult(true);
    await tester.pump();
    expect(find.text('Map ready'), findsOneWidget);
    expect(key('map-attribution'), findsOneWidget);
  });

  testWidgets('zoom and reset command port; retry retains viewport and ignores old callbacks', (tester) async {
    final fake = FakeMap();
    await tester.pumpWidget(page(fake, demo()));
    await open(tester);
    final old = fake.spec!;
    old.onReady(fake.port);
    old.onViewportChanged(const MapViewport(31, 72, 17));
    await tester.pump();
    await tapVisible(tester, key('map-zoom-in'));
    expect(fake.port.moves.last.zoom, 18);
    await tapVisible(tester, key('map-zoom-out'));
    expect(fake.port.moves.last.zoom, 16);
    await tapVisible(tester, key('map-reset'));
    expect(fake.port.moves.last, same(MapViewport.overview));
    old.onTileResult(false);
    await tester.pump();
    expect(key('map-retry'), findsOneWidget);
    await tapVisible(tester, key('map-retry'));
    await tester.pump();
    expect(fake.spec!.initialViewport.latitude, 31);
    expect(fake.spec!.initialViewport.zoom, 17);
    old.onTileResult(true);
    old.onReady(fake.port);
    await tester.pump();
    expect(find.text('Loading map…'), findsOneWidget);
    expect(tester.widget<IconButton>(key('map-zoom-in')).onPressed, isNull);
    fake.spec!.onReady(fake.port);
    fake.spec!.onTileResult(true);
    await tester.pump();
    expect(find.text('Map ready'), findsOneWidget);
  });

  testWidgets('loading timeout, partial tile errors and safe disposal', (tester) async {
    final fake = FakeMap();
    await tester.pumpWidget(page(fake, demo(), timeout: const Duration(seconds: 2)));
    await open(tester);
    await tester.pump(const Duration(seconds: 3));
    expect(key('map-retry'), findsOneWidget);
    expect(find.textContaining('taking longer'), findsOneWidget);
    fake.spec!.onTileResult(true);
    await tester.pump();
    expect(find.text('Map ready'), findsOneWidget);
    fake.spec!.onTileResult(false);
    await tester.pump();
    expect(find.textContaining('Some tiles failed'), findsOneWidget);
    final disposed = fake.spec!;
    await tester.pumpWidget(const SizedBox());
    disposed.onTileResult(false);
    disposed.onReady(fake.port);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('provider change invalidates previous consent and viewport', (tester) async {
    final fake = FakeMap();
    await tester.pumpWidget(page(fake, demo()));
    await open(tester);
    final old = fake.spec!;
    old.onViewportChanged(const MapViewport(40, 80, 10));
    final replacement = MapProviderConfig.resolve(mode: 'configured',
      approved: true, tileUrl: 'https://tiles.example.org/{z}/{x}/{y}.png',
      attribution: 'Example tiles',
      attributionUrl: 'https://tiles.example.org/license');
    await tester.pumpWidget(page(fake, replacement));
    expect(key('map-open'), findsOneWidget);
    old.onTileResult(true);
    await open(tester);
    expect(fake.spec!.initialViewport, same(MapViewport.overview));
    expect(find.text('Loading map…'), findsOneWidget);
  });

  testWidgets('theme, compact layout and external attribution', (tester) async {
    final fake = FakeMap();
    Uri? opened;
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(page(fake, demo(), brightness: Brightness.dark,
      onAttribution: (uri) async { opened = uri; return true; }));
    await open(tester);
    fake.spec!.onReady(fake.port);
    fake.spec!.onTileResult(true);
    await tester.pump();
    expect(Theme.of(tester.element(key('map-status'))).brightness, Brightness.dark);
    expect(key('map-attribution'), findsOneWidget);
    await tapVisible(tester, key('map-attribution'));
    await tester.pump();
    expect(opened, Uri.parse('https://www.openstreetmap.org/copyright'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('map preview settings route opens and returns without networking', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: SettingsSection(
        enabled: true, onLogout: () async {}))),
    ));
    await tapVisible(tester, key('settings-map-preview'));
    await tester.pumpAndSettle();
    expect(find.byType(MapPreviewScreen), findsOneWidget);
    // Build flags may enable a demo, but without tapping Open no tile loads.
    expect(find.byType(RasterMapSurface), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(key('settings-logout'), findsOneWidget);
  });
}
