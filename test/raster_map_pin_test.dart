// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/delivery_location.dart';
import 'package:shopease/services/map_provider.dart';
import 'package:shopease/widgets/map_surface.dart';
import 'raster_map_surface_test.dart' show MemoryTiles;

void main() {
  testWidgets('real map taps replace the visible marker; dragging does not select', (tester) async {
    final tiles = MemoryTiles();
    DeliveryCoordinate? selected;
    var selections = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: StatefulBuilder(
      builder: (context, setState) => RasterMapSurface(
        tileProviderFactory: (_) => tiles,
        spec: MapSurfaceSpec(
          config: MapProviderConfig.resolve(mode: 'demo'),
          initialViewport: const MapViewport(31, 73, 10),
          onReady: (_) {},
          onViewportChanged: (_) {},
          onTileResult: (_) {},
          selectedPin: selected,
          onPinTap: (pin) => setState(() {
            selected = pin;
            selections++;
          }),
        ),
      ),
    ))));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    final map = find.byType(FlutterMap);
    expect(find.byKey(const ValueKey('map-selected-marker')), findsNothing);
    await tester.tapAt(tester.getCenter(map));
    // flutter_map waits for the double-tap gesture window before selecting.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(selected, isNotNull);
    expect(selected!.latitude, closeTo(31, 0.001));
    expect(selected!.longitude, closeTo(73, 0.001));
    expect(find.byKey(const ValueKey('map-selected-marker')), findsOneWidget);
    final first = selected;
    await tester.tapAt(tester.getCenter(map) + const Offset(70, 30));
    // flutter_map waits for the double-tap gesture window before selecting.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(selected, isNot(first));
    expect(selections, 2);
    final second = selected;
    await tester.drag(map, const Offset(80, 0));
    // flutter_map waits for the double-tap gesture window before selecting.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(selected, second);
    expect(selections, 2);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
