import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/map_provider.dart';
import 'map_surface.dart';

/// Reusable, consent-gated map foundation. No pin, GPS or Firestore in Phase 11.
/// A new map attempt is isolated by generation and preserves camera on retry.
class DeliveryMap extends StatefulWidget {
  const DeliveryMap({super.key, required this.config,
    this.surfaceBuilder = buildRasterMapSurface,
    this.loadTimeout = MapProviderConfig.loadingTimeout,
    this.openAttribution = _openAttribution,
  });

  final MapProviderConfig config;
  final MapSurfaceBuilder surfaceBuilder;
  final Duration loadTimeout;
  final Future<bool> Function(Uri) openAttribution;

  static Future<bool> _openAttribution(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  State<DeliveryMap> createState() => _DeliveryMapState();
}

class _DeliveryMapState extends State<DeliveryMap> {
  bool _consented = false;
  bool _loaded = false;
  bool _failed = false;
  bool _timedOut = false;
  int _generation = 0;
  Timer? _timer;
  MapControllerPort? _port;
  MapViewport _viewport = MapViewport.overview;

  @override
  void didUpdateWidget(covariant DeliveryMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final a = oldWidget.config;
    final b = widget.config;
    if (a.mode != b.mode || a.tileUrl != b.tileUrl ||
        a.attribution != b.attribution || a.attributionUrl != b.attributionUrl ||
        a.problem != b.problem) {
      // A new provider never inherits consent or a previous viewport.
      _timer?.cancel();
      _generation++;
      _consented = false;
      _port = null;
      _viewport = MapViewport.overview;
      _loaded = _failed = _timedOut = false;
    }
  }

  bool _current(int generation) =>
      mounted && _consented && generation == _generation;

  void _begin() {
    if (!mounted || !widget.config.available) return;
    _timer?.cancel();
    final generation = ++_generation;
    setState(() {
      _consented = true;
      _port = null;
      _loaded = _failed = _timedOut = false;
    });
    _timer = Timer(widget.loadTimeout, () {
      if (!_current(generation) || _loaded) return;
      setState(() => _timedOut = true);
    });
  }

  void _ready(int generation, MapControllerPort port) {
    if (!_current(generation) || identical(_port, port)) return;
    setState(() => _port = port);
  }

  void _cameraChanged(int generation, MapViewport viewport) {
    if (!_current(generation) || !viewport.displayable) return;
    // No root rebuild for each finger movement; only camera state is retained.
    _viewport = viewport;
  }

  void _tileResult(int generation, bool ok) {
    if (!_current(generation)) return;
    if (ok && !_loaded) {
      _timer?.cancel();
      setState(() {
        _loaded = true;
        _timedOut = false;
      });
    } else if (!ok && !_failed) {
      setState(() => _failed = true);
    }
  }

  void _zoom(double delta) {
    if (_port == null) return;
    _port!.move(_viewport.zoomBy(delta));
  }

  void _reset() => _port?.move(MapViewport.overview);

  @override
  void dispose() {
    _generation++;
    _timer?.cancel();
    _port = null;
    super.dispose();
  }

  Future<void> _showAttribution() async {
    final url = widget.config.attributionUrl;
    if (url == null) return;
    bool opened = false;
    try {
      opened = await widget.openAttribution(url);
    } catch (_) {
      // Provider URL and underlying exception never appear in UI logs.
    }
    if (!opened && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Could not open the map attribution link.')));
    }
  }

  Widget _gate(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final available = widget.config.available;
    return Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(Icons.map_outlined, size: 64, color: color.primary),
            const SizedBox(height: 20),
            Text(available ? 'Explore the map' : 'Map unavailable',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            Text(available ? widget.config.disclosure :
              widget.config.problem ?? 'Maps have not been enabled for this build. '
                'You can continue shopping and enter delivery addresses manually.',
              textAlign: TextAlign.center),
            if (available) ...[
              const SizedBox(height: 20),
              FilledButton.icon(key: const ValueKey('map-open'),
                onPressed: _begin, icon: const Icon(Icons.map),
                label: const Text('Open map')),
              TextButton(key: const ValueKey('map-attribution-gate'),
                onPressed: _showAttribution, child: Text(widget.config.attribution)),
            ] else ...[
              const SizedBox(height: 12),
              const Text('Enable a classroom demo or an approved map provider '
                'using the setup guide.', textAlign: TextAlign.center),
            ],
          ]),
      ),
    ));
  }

  Widget _status(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final issue = _failed || _timedOut;
    final message = _loaded
        ? (_failed ? 'Some tiles failed to load. Retry if needed.' : 'Map ready')
        : (_failed ? 'Map tiles could not load. Check your connection or retry.'
            : (_timedOut ? 'The map is taking longer than expected. Try again.'
                         : 'Loading map…'));
    return Material(
      color: issue ? color.errorContainer : color.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(children: [
          if (!_loaded && !issue)
            SizedBox(width: 18, height: 18, child: CircularProgressIndicator(
              strokeWidth: 2, color: color.primary))
          else
            Icon(issue ? Icons.info_outline : Icons.check_circle_outline,
              color: issue ? color.onErrorContainer : color.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Semantics(liveRegion: true, child: Text(message,
            key: const ValueKey('map-status'),
            style: TextStyle(color: issue ? color.onErrorContainer : color.onSurface)))),
          if (issue)
            TextButton(key: const ValueKey('map-retry'), onPressed: _begin,
              child: const Text('Retry')),
        ]),
      ),
    );
  }

  Widget _controls(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    elevation: 2,
    borderRadius: BorderRadius.circular(12),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(key: const ValueKey('map-zoom-out'), tooltip: 'Zoom out',
        onPressed: _port == null ? null : () => _zoom(-1), icon: const Icon(Icons.remove)),
      IconButton(key: const ValueKey('map-zoom-in'), tooltip: 'Zoom in',
        onPressed: _port == null ? null : () => _zoom(1), icon: const Icon(Icons.add)),
      IconButton(key: const ValueKey('map-reset'), tooltip: 'Reset map view',
        onPressed: _port == null ? null : _reset,
        icon: const Icon(Icons.center_focus_strong)),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.config.available || !_consented) return _gate(context);
    final generation = _generation;
    final spec = MapSurfaceSpec(
      config: widget.config,
      initialViewport: _viewport,
      onReady: (port) => _ready(generation, port),
      onViewportChanged: (viewport) => _cameraChanged(generation, viewport),
      onTileResult: (ok) => _tileResult(generation, ok),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _status(context),
      Expanded(child: ClipRect(child: Stack(fit: StackFit.expand, children: [
        KeyedSubtree(key: ValueKey('map-surface-$generation'),
          child: widget.surfaceBuilder(context, spec)),
        Positioned(top: 8, right: 8, child: _controls(context)),
      ]))),
      Material(
        color: Theme.of(context).colorScheme.surface,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Wrap(alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (widget.config.isDemo)
                const Text('Classroom demo • Not a delivery location'),
              TextButton(key: const ValueKey('map-attribution'),
                onPressed: _showAttribution, child: Text(widget.config.attribution)),
            ]),
        ),
      ),
    ]);
  }
}
