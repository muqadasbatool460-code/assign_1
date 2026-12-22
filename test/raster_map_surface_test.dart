import 'dart:convert';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/services/map_provider.dart';
import 'package:shopease/widgets/map_surface.dart';

/// Offline renderer test: every tile is a synthetic valid PNG.
class MemoryTiles extends TileProvider {
  int requests = 0;
  final ImageProvider<Object> image = MemoryImage(base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR4nGOcu/sxAwMDEwMDAwMDAwAaqAI/bn7htwAAAABJRU5ErkJggg==',
  ));

  @override
  ImageProvider<Object> getImage(TileCoordinates coordinates, TileLayer options) {
    requests++;
    return image;
  }
}

void main() {
  testWidgets('actual flutter_map adapter pan and zoom using synthetic offline tiles', (tester) async {
    final tiles = MemoryTiles();
    MapControllerPort? controller;
    MapViewport? latest;
    final results = <bool>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: RasterMapSurface(
      tileProviderFactory: (_) => tiles,
      spec: MapSurfaceSpec(
        config: MapProviderConfig.resolve(mode: 'demo'),
        initialViewport: MapViewport.overview,
        onReady: (value) => controller = value,
        onViewportChanged: (value) => latest = value,
        onTileResult: results.add,
      ),
    ))));
    // Real image decoding can need runAsync for widget tests. Do not touch an
    // external tile host; the adapter uses MemoryTiles exclusively.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(controller, isNotNull);
    expect(tiles.requests, greaterThan(0));
    controller!.move(const MapViewport(31, 72, 7));
    await tester.pumpAndSettle();
    expect(latest!.zoom, 7);
    expect(latest!.latitude, closeTo(31, 0.0001));
    await tester.drag(find.byType(FlutterMap), const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(latest!.longitude, isNot(closeTo(72, 0.0001)));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
