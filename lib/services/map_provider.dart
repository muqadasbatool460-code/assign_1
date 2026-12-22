import 'package:flutter/foundation.dart';

/// Build-time, non-personal configuration for ShopEase's raster map.
enum ShopMapMode { disabled, demo, configured }

class MapProviderConfig {
  const MapProviderConfig._({
    required this.mode,
    this.tileUrl = '',
    this.attribution = '',
    this.attributionUrl,
    this.problem,
  });

  static const demoTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const demoAttribution = '© OpenStreetMap contributors';
  static const userAgent = 'ShopEase/3.1 (com.example.assignment1)';
  static const cacheSizeBytes = 100 * 1024 * 1024;
  static const loadingTimeout = Duration(seconds: 15);

  final ShopMapMode mode;
  final String tileUrl;
  final String attribution;
  final Uri? attributionUrl;
  // Deliberately generic: no endpoint, credentials, coordinates or raw error.
  final String? problem;

  bool get available => mode != ShopMapMode.disabled && problem == null;
  bool get isDemo => mode == ShopMapMode.demo;

  factory MapProviderConfig.fromEnvironment() => MapProviderConfig.resolve(
    mode: const String.fromEnvironment('SHOPEASE_MAP_MODE', defaultValue: kIsWeb && kDebugMode ? 'demo' : 'disabled'),
    tileUrl: const String.fromEnvironment('SHOPEASE_TILE_URL_TEMPLATE'),
    attribution: const String.fromEnvironment('SHOPEASE_TILE_ATTRIBUTION'),
    attributionUrl: const String.fromEnvironment('SHOPEASE_TILE_ATTRIBUTION_URL'),
    approved: const bool.fromEnvironment('SHOPEASE_TILE_PROVIDER_APPROVED'),
  );

  factory MapProviderConfig.resolve({
    required String mode,
    String tileUrl = '',
    String attribution = '',
    String attributionUrl = '',
    bool approved = false,
  }) {
    if (mode == 'disabled') {
      return const MapProviderConfig._(mode: ShopMapMode.disabled);
    }
    if (mode == 'demo') {
      return MapProviderConfig._(
        mode: ShopMapMode.demo,
        tileUrl: demoTileUrl,
        attribution: demoAttribution,
        attributionUrl: Uri.parse('https://www.openstreetmap.org/copyright'),
      );
    }
    if (mode != 'configured') {
      return const MapProviderConfig._(mode: ShopMapMode.disabled,
        problem: 'The map mode is not supported.');
    }
    if (!approved) {
      return const MapProviderConfig._(mode: ShopMapMode.disabled,
        problem: 'The configured tile provider has not been approved.');
    }
    final url = _validatedTemplate(tileUrl.trim());
    final legal = _httpsUri(attributionUrl.trim());
    final label = attribution.trim();
    if (url == null || legal == null || label.isEmpty ||
        label.length > 120 || label.contains(RegExp(r'[\x00-\x1F\x7F]'))) {
      return const MapProviderConfig._(mode: ShopMapMode.disabled,
        problem: 'Map configuration is incomplete or invalid.');
    }
    return MapProviderConfig._(mode: ShopMapMode.configured,
      tileUrl: url, attribution: label, attributionUrl: legal);
  }

  static Uri? _httpsUri(String value) {
    if (value.isEmpty || value.contains(RegExp(r'[\s\\]'))) return null;
    // Uri normalizes an empty user-info prefix; guard the raw authority first.
    final authority = RegExp(r'^https://([^/?#]+)', caseSensitive: false)
        .firstMatch(value)?.group(1);
    if (authority == null || authority.contains('@') || authority.contains('%')) {
      return null;
    }
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https' || !uri.hasAuthority ||
        uri.host.isEmpty || uri.userInfo.isNotEmpty || uri.hasQuery ||
        uri.hasFragment || uri.port != 443) {
      return null;
    }
    // Reject an empty user-info prefix too (https://@host).
    if (uri.authority.contains('@')) return null;
    return uri;
  }

  static String? _validatedTemplate(String template) {
    // Restrict placeholders to a fixed HTTPS tile path. No URL query tokens,
    // private coordinates, user-controlled hosts, or arbitrary replacements.
    if (template.length > 512 || template.contains('%')) return null;
    for (final token in const ['{z}', '{x}', '{y}']) {
      if (token.allMatches(template).length != 1) return null;
    }
    final probe = template.replaceAll('{z}', '5').replaceAll('{x}', '12')
        .replaceAll('{y}', '15');
    if (probe.contains('{') || probe.contains('}')) return null;
    final parsed = _httpsUri(probe);
    if (parsed == null) return null;
    final slash = template.indexOf('/', 'https://'.length);
    if (slash < 0 || template.substring(0, slash).contains('{')) return null;
    // The community standard raster endpoint is explicitly demo-only, even
    // when a user/operator supplies its address as a configured provider.
    final host = parsed.host.toLowerCase().replaceFirst(RegExp(r'\.+$'), '');
    if (host == 'openstreetmap.org' || host.endsWith('.openstreetmap.org')) {
      return null;
    }
    return template;
  }

  String get disclosure => isDemo
      ? 'Explore public landmarks for classroom practice only. Do not navigate '
        'to private delivery addresses. Map tiles are requested from OpenStreetMap.'
      : 'The approved map provider receives your IP address and the area being '
        'viewed. This preview does not use GPS or save a delivery location.';
}

/// Provider-independent camera state. Camera coordinates are not delivery pins.
class MapViewport {
  const MapViewport(this.latitude, this.longitude, this.zoom);

  // A public city-level initial view; not the customer's location.
  static const overview = MapViewport(30.3753, 69.3451, 5);
  static const minZoom = 3.0;
  static const maxZoom = 18.0;
  static const mercatorLimit = 85.05112878;

  final double latitude, longitude, zoom;

  bool get displayable => latitude.isFinite && longitude.isFinite && zoom.isFinite &&
      latitude.abs() <= mercatorLimit && longitude.abs() <= 180 &&
      zoom >= minZoom && zoom <= maxZoom;

  /// Normalize only ephemeral camera movement, never stored delivery data.
  static MapViewport? fromCamera(double latitude, double longitude, double zoom) {
    if (!latitude.isFinite || !longitude.isFinite || !zoom.isFinite) return null;
    return MapViewport(
      latitude.clamp(-mercatorLimit, mercatorLimit).toDouble(),
      ((longitude + 180) % 360) - 180,
      zoom.clamp(minZoom, maxZoom).toDouble(),
    );
  }

  MapViewport zoomBy(double delta) =>
      MapViewport(latitude, longitude, (zoom + delta).clamp(minZoom, maxZoom).toDouble());
}
