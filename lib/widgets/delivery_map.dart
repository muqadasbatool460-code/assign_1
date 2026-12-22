import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/map_provider.dart';
import '../models/delivery_location.dart';
import 'map_surface.dart';

/// Reusable, consent-gated map with optional manual pin selection. No GPS or storage.
/// A new map attempt is isolated by generation and preserves camera on retry.
class DeliveryMap extends StatefulWidget {
  const DeliveryMap({super.key, required this.config,
    this.surfaceBuilder = buildRasterMapSurface,
    this.loadTimeout = MapProviderConfig.loadingTimeout,
    this.openAttribution = _openAttribution,
    this.selectedPin,
    this.historicalDestination,
    this.destinationIsActive,
    this.cameraRequest,
    this.onPinSelected,
    this.onSelectionAvailabilityChanged,
  });

  final MapProviderConfig config;
  final MapSurfaceBuilder surfaceBuilder;
  final Duration loadTimeout;
  final Future<bool> Function(Uri) openAttribution;
  /// Selection is opt-in. Map preview alone still has no selection handlers.
  final DeliveryCoordinate? selectedPin;
  /// Read-only confirmed order destination. Never rendered in demo mode.
  final DeliveryCoordinate? historicalDestination;
  final bool Function()? destinationIsActive;
  /// A new object is a deliberate, one-time move. Never used in demo mode.
  final MapViewport? cameraRequest;
  final ValueChanged<DeliveryCoordinate>? onPinSelected;
  final ValueChanged<bool>? onSelectionAvailabilityChanged;

  static Future<bool> _openAttribution(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  State<DeliveryMap> createState() => _DeliveryMapState();
}

class _DeliveryMapState extends State<DeliveryMap> with WidgetsBindingObserver {
  bool _foreground = true;
  bool _consented = false;
  bool _loaded = false;
  bool _failed = false;
  bool _timedOut = false;
  int _generation = 0;
  Timer? _timer;
  MapControllerPort? _port;
  MapViewport _viewport = MapViewport.overview;
  bool _reportedSelectionReady = false;

  void _applyCameraRequest(MapViewport request, int generation) {
    if (!_current(generation) || widget.config.isDemo || !_selectionReady ||
        !identical(widget.cameraRequest, request) || !request.displayable ||
        widget.selectedPin?.latitude != request.latitude ||
        widget.selectedPin?.longitude != request.longitude) {
      return;
    }
    _viewport = request;
    _port?.move(request);
  }

  bool get _historical => widget.historicalDestination != null;
  bool get _destinationActive => widget.destinationIsActive?.call() ?? true;
  bool get _available => _foreground && widget.config.available && _destinationActive && (!_historical ||
      (!widget.config.isDemo && widget.historicalDestination!.displayable));

  MapViewport get _destinationViewport {
    final pin = widget.historicalDestination;
    return pin != null && pin.displayable && !widget.config.isDemo
        ? MapViewport(pin.latitude, pin.longitude, 15) : MapViewport.overview;
  }

  bool get _selectionReady => !_historical && widget.onPinSelected != null &&
      _available && _consented && _port != null &&
      _loaded && !_failed && !_timedOut;

  void _notifySelectionReady() {
    final ready = _selectionReady;
    if (_reportedSelectionReady == ready) return;
    _reportedSelectionReady = ready;
    widget.onSelectionAvailabilityChanged?.call(ready);
  }

  bool _visibleLifecycle(AppLifecycleState? state) =>
      state == null || state == AppLifecycleState.resumed ||
      state == AppLifecycleState.inactive;

  @override
  void initState() {
    super.initState();
    _foreground = _visibleLifecycle(WidgetsBinding.instance.lifecycleState);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Inactive also covers native permission dialogs. Hide/paused/detached
    // actually suspend rendering. Resume never starts tile requests.
    final foreground = _visibleLifecycle(state);
    if (!mounted || foreground == _foreground) return;
    setState(() {
      _foreground = foreground;
      if (!foreground) {
        _timer?.cancel();
        _generation++;
        _consented = false;
        _port = null;
        _viewport = MapViewport.overview;
        _loaded = _failed = _timedOut = false;
      }
    });
    _notifySelectionReady();
  }

  @override
  void didUpdateWidget(covariant DeliveryMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final a = oldWidget.config;
    final b = widget.config;
    if (a.mode != b.mode || a.tileUrl != b.tileUrl ||
        a.attribution != b.attribution || a.attributionUrl != b.attributionUrl ||
        a.problem != b.problem ||
        oldWidget.historicalDestination != widget.historicalDestination) {
      // A new provider or historical destination never inherits consent or camera.
      _timer?.cancel();
      _generation++;
      _consented = false;
      _port = null;
      _viewport = MapViewport.overview;
      _loaded = _failed = _timedOut = false;
      final generation = _generation;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && generation == _generation) _notifySelectionReady();
      });
      return;
    }
    final request = widget.cameraRequest;
    if (request != null && !identical(request, oldWidget.cameraRequest)) {
      final generation = _generation;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _applyCameraRequest(request, generation);
      });
    }
  }

  bool _current(int generation) =>
      mounted && _available && _consented && generation == _generation;

  void _begin() {
    if (!mounted || !_available) return;
    if (_consented && !_failed && !_timedOut) return;
    _timer?.cancel();
    final generation = ++_generation;
    // Previous scoped selection can center the initial view only after consent.
    // Retry keeps the ephemeral viewport and selection; no automatic selection.
    if (!_consented && _historical) {
      _viewport = _destinationViewport;
    } else if (!_consented && widget.onPinSelected != null &&
        widget.selectedPin?.displayable == true) {
      final pin = widget.selectedPin!;
      _viewport = MapViewport(pin.latitude, pin.longitude, 15);
    }
    setState(() {
      _consented = true;
      _port = null;
      _loaded = _failed = _timedOut = false;
    });
    _notifySelectionReady();
    _timer = Timer(widget.loadTimeout, () {
      if (!_current(generation) || _loaded) return;
      setState(() => _timedOut = true);
      _notifySelectionReady();
    });
  }

  void _ready(int generation, MapControllerPort port) {
    if (!_current(generation) || identical(_port, port)) return;
    setState(() => _port = port);
    _notifySelectionReady();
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
    _notifySelectionReady();
  }

  void _select(int generation, DeliveryCoordinate pin) {
    if (!_current(generation) || !_selectionReady || !pin.displayable) return;
    widget.onPinSelected?.call(pin);
  }

  void _selectCenter() {
    final pin = DeliveryCoordinate.tryCreate(_viewport.latitude, _viewport.longitude);
    if (pin != null) _select(_generation, pin);
  }

  void _zoom(double delta) {
    if (_port == null || !_available) return;
    _port!.move(_viewport.zoomBy(delta));
  }

  void _reset() {
    if (_available) _port?.move(_destinationViewport);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _generation++;
    _timer?.cancel();
    _port = null;
    super.dispose();
  }

  Future<void> _showAttribution() async {
    final url = widget.config.attributionUrl;
    if (url == null || !_available) return;
    bool opened = false;
    try {
      opened = await widget.openAttribution(url);
    } catch (_) {
      // Provider URL and underlying exception never appear in UI logs.
    }
    if (!opened && mounted && _available) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Could not open the map attribution link.')));
    }
  }

  Widget _gate(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final available = _available;
    return Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(Icons.map_outlined, size: 64, color: color.primary),
            const SizedBox(height: 20),
            Text(!_foreground ? 'Map paused' : available ? (_historical ? 'View saved destination' : 'Explore the map') : 'Map unavailable',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            Text(!_foreground ? 'Return to ShopEase and open the map again.' : available ? (_historical
              ? 'Opening the map shares the area around the original delivery pin and your IP address with the approved map provider. The pin is read-only.'
              : widget.config.isDemo || widget.onPinSelected == null
              ? widget.config.disclosure
              : 'The approved map provider receives your IP address and the area being viewed. '
                'If you later choose device location, the map may request tiles around it. '
                'Nothing is saved here.') :
              _historical ? 'A configured, approved provider is required to view a private saved destination. The original text address is still available.' :
              widget.config.problem ?? 'Maps have not been enabled for this build. '
                'You can continue shopping and enter delivery addresses manually.',
              textAlign: TextAlign.center),
            if (available) ...[
              const SizedBox(height: 20),
              FilledButton(key: const ValueKey('map-open'),
                onPressed: _begin,
                child: const Text('Open map', textAlign: TextAlign.center)),
              TextButton(key: const ValueKey('map-attribution-gate'),
                onPressed: _showAttribution, child: Text(widget.config.attribution)),
            ] else ...[
              const SizedBox(height: 12),
              if (_foreground && !_historical) const Text('Enable a classroom demo or an approved map provider '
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
        child: LayoutBuilder(builder: (context, constraints) {
          final compact = constraints.maxWidth < 280 ||
              MediaQuery.textScalerOf(context).scale(14) > 23;
          final messageRow = Row(children: [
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
          ]);
          final retry = TextButton(key: const ValueKey('map-retry'), onPressed: _begin,
            child: const Text('Retry'));
          if (!issue) return messageRow;
          // Keep the action within the width even under accessibility text scaling.
          if (compact) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [messageRow, retry]);
          }
          return Row(children: [Expanded(child: messageRow), retry]);
        }),
      ),
    );
  }

  Widget _controls(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    elevation: 2,
    borderRadius: BorderRadius.circular(12),
    child: Wrap(children: [
      IconButton(key: const ValueKey('map-zoom-out'), tooltip: 'Zoom out',
        onPressed: _port == null ? null : () => _zoom(-1), icon: const Icon(Icons.remove)),
      IconButton(key: const ValueKey('map-zoom-in'), tooltip: 'Zoom in',
        onPressed: _port == null ? null : () => _zoom(1), icon: const Icon(Icons.add)),
      IconButton(key: const ValueKey('map-reset'), tooltip: _historical ? 'Recenter saved destination' : 'Reset map view',
        onPressed: _port == null ? null : _reset,
        icon: const Icon(Icons.center_focus_strong)),
      if (!_historical && widget.onPinSelected != null)
        IconButton(key: const ValueKey('map-use-center'), tooltip: 'Place pin at map center',
          onPressed: _selectionReady ? _selectCenter : null,
          icon: const Icon(Icons.add_location_alt_outlined)),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    if (!_available || !_consented) return _gate(context);
    final generation = _generation;
    final spec = MapSurfaceSpec(
      config: widget.config,
      initialViewport: _viewport,
      onReady: (port) => _ready(generation, port),
      onViewportChanged: (viewport) => _cameraChanged(generation, viewport),
      onTileResult: (ok) => _tileResult(generation, ok),
      selectedPin: _historical ? widget.historicalDestination :
        widget.onPinSelected == null ? null : widget.selectedPin,
      onPinTap: _historical || widget.onPinSelected == null ? null : (pin) => _select(generation, pin),
    );
    return LayoutBuilder(builder: (context, constraints) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ConstrainedBox(constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.30),
        child: SingleChildScrollView(child: _status(context))),
      Expanded(child: ClipRect(child: Stack(fit: StackFit.expand, children: [
        KeyedSubtree(key: ValueKey('map-surface-$generation'),
          child: widget.surfaceBuilder(context, spec)),
        if (!_historical && widget.onPinSelected != null)
          IgnorePointer(child: Center(child: Icon(Icons.add,
            size: 26, color: Theme.of(context).colorScheme.primary))),
        Positioned(top: 8, right: 8, left: 8, child: Align(
          alignment: Alignment.topRight, child: _controls(context))),
      ]))),
      ConstrainedBox(constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.30),
        child: SingleChildScrollView(child: Material(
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
      ))),
    ]));
  }
}
