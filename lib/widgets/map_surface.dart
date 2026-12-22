// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/map_provider.dart';
import '../models/delivery_location.dart';

/// Renderer-independent command port, attached only while a surface is alive.
abstract class MapControllerPort {
  void move(MapViewport viewport);
}

/// Testable renderer contract. No Firebase, user address or GPS dependency.
class MapSurfaceSpec {
  const MapSurfaceSpec({
    required this.config,
    required this.initialViewport,
    required this.onReady,
    required this.onViewportChanged,
    required this.onTileResult,
    this.selectedPin,
    this.onPinTap,
  });
  final MapProviderConfig config;
  final MapViewport initialViewport;
  final ValueChanged<MapControllerPort> onReady;
  final ValueChanged<MapViewport> onViewportChanged;
  final ValueChanged<bool> onTileResult;
  // Absent in ordinary map previews. Renderer cannot make a selection itself.
  final DeliveryCoordinate? selectedPin;
  final ValueChanged<DeliveryCoordinate>? onPinTap;
}

typedef MapSurfaceBuilder = Widget Function(BuildContext context, MapSurfaceSpec spec);
typedef RasterTileProviderFactory = TileProvider Function(MapProviderConfig config);

/// Explicitly created only after the caller has approved network rendering.
TileProvider createRasterTileProvider(MapProviderConfig config) {
  if (!config.available) throw StateError('Map provider unavailable');
  return NetworkTileProvider(
    headers: kIsWeb ? const <String, String>{} : {'User-Agent': MapProviderConfig.userAgent},
    // Only classroom/public-landmark tiles use the persistent HTTP cache.
    // Configured maps can reveal a private address from tile keys/viewport.
    // flutter_map still uses its bounded in-process image cache.
    cachingProvider: config.isDemo
        ? BuiltInMapCachingProvider.getOrCreateInstance(
            maxCacheSize: MapProviderConfig.cacheSizeBytes,
          )
        : DisabledMapCachingProvider(),
    silenceExceptions: false,
    attemptDecodeOfHttpErrorResponses: false,
    abortObsoleteRequests: true,
  );
}

Widget buildRasterMapSurface(BuildContext context, MapSurfaceSpec spec) =>
    RasterMapSurface(spec: spec);

/// flutter_map adapter. The rest of the UI knows only [MapSurfaceSpec].
class RasterMapSurface extends StatefulWidget {
  const RasterMapSurface({super.key, required this.spec,
    this.tileProviderFactory = createRasterTileProvider});

  final MapSurfaceSpec spec;
  final RasterTileProviderFactory tileProviderFactory;

  @override
  State<RasterMapSurface> createState() => _RasterMapSurfaceState();
}

class _RasterMapSurfaceState extends State<RasterMapSurface>
    implements MapControllerPort {
  final MapController _controller = MapController();
  late final TileProvider _tiles;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _tiles = widget.tileProviderFactory(widget.spec.config);
  }

  void _report(bool ok) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.spec.onTileResult(ok);
    });
  }

  void _mapReady() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _ready) return;
      _ready = true;
      widget.spec.onReady(this);
    });
  }

  @override
  void move(MapViewport viewport) {
    if (!mounted || !_ready || !viewport.displayable) return;
    _controller.move(LatLng(viewport.latitude, viewport.longitude), viewport.zoom);
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.spec.initialViewport;
    return FlutterMap(
      mapController: _controller,
      options: MapOptions(
        initialCenter: LatLng(initial.latitude, initial.longitude),
        initialZoom: initial.zoom,
        minZoom: MapViewport.minZoom,
        maxZoom: MapViewport.maxZoom,
        cameraConstraint: const CameraConstraint.containLatitude(
          -MapViewport.mercatorLimit, MapViewport.mercatorLimit),
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onMapReady: _mapReady,
        onTap: widget.spec.onPinTap == null ? null : (_, point) {
          final selected = DeliveryCoordinate.tryCreate(point.latitude, point.longitude);
          if (selected != null && selected.displayable) {
            widget.spec.onPinTap?.call(selected);
          }
        },
        onPositionChanged: (camera, _) {
          final viewport = MapViewport.fromCamera(
            camera.center.latitude, camera.center.longitude, camera.zoom);
          if (viewport != null) widget.spec.onViewportChanged(viewport);
        },
        backgroundColor: Theme.of(context).colorScheme.surface,
      ),
      children: [
        TileLayer(
          urlTemplate: widget.spec.config.tileUrl,
          userAgentPackageName: 'com.example.assignment1',
          tileProvider: _tiles,
          minNativeZoom: MapViewport.minZoom.toInt(),
          maxNativeZoom: MapViewport.maxZoom.toInt(),
          retinaMode: false,
          keepBuffer: 1,
          panBuffer: 0,
          evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
          errorTileCallback: (_, _, _) => _report(false),
          // Tile readiness is reported only after a raster is decoded, not
          // merely when the camera controller attaches.
          tileBuilder: (context, tileWidget, tile) => _TileDecodeObserver(
            tile: tile, onResult: _report, child: tileWidget),
        ),
        if (widget.spec.selectedPin?.displayable == true)
          MarkerLayer(markers: [
            Marker(
              point: LatLng(widget.spec.selectedPin!.latitude,
                widget.spec.selectedPin!.longitude),
              width: 34, height: 34,
              alignment: Alignment.center,
              child: IgnorePointer(child: Semantics(
                label: 'Selected map pin',
                child: Container(
                  key: const ValueKey('map-selected-marker'),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.secondary,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 5)],
                  ),
                  child: Icon(Icons.adjust, size: 21,
                    color: Theme.of(context).colorScheme.onSecondary),
                ),
              )),
            ),
          ]),
      ],
    );
  }

  @override
  void dispose() {
    _ready = false;
    // TileLayer owns disposal of the TileProvider and its HTTP client.
    _controller.dispose();
    super.dispose();
  }
}

/// React to asynchronous tile completion even if its widget is already built.
/// One report per TileImage; failure is also reported by TileLayer's callback.
class _TileDecodeObserver extends StatefulWidget {
  const _TileDecodeObserver({required this.tile, required this.onResult,
    required this.child});

  final TileImage tile;
  final ValueChanged<bool> onResult;
  final Widget child;

  @override
  State<_TileDecodeObserver> createState() => _TileDecodeObserverState();
}

class _TileDecodeObserverState extends State<_TileDecodeObserver> {
  bool _reported = false;

  @override
  void initState() {
    super.initState();
    widget.tile.addListener(_check);
    _check();
  }

  @override
  void didUpdateWidget(covariant _TileDecodeObserver oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tile != widget.tile) {
      oldWidget.tile.removeListener(_check);
      _reported = false;
      widget.tile.addListener(_check);
      _check();
    }
  }

  void _check() {
    if (_reported || widget.tile.loadFinishedAt == null) return;
    _reported = true;
    widget.onResult(!widget.tile.loadError);
  }

  @override
  void dispose() {
    widget.tile.removeListener(_check);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
