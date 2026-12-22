import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/services/map_provider.dart';

void main() {
  const valid = 'https://tiles.example.org/raster/{z}/{x}/{y}.png';
  MapProviderConfig configured(String url, {bool approved = true,
    String attribution = 'Example contributors',
    String legalUrl = 'https://tiles.example.org/license'}) =>
      MapProviderConfig.resolve(mode: 'configured', tileUrl: url,
        attribution: attribution, attributionUrl: legalUrl, approved: approved);

  test('disabled and invalid mode fail closed', () {
    for (final mode in ['disabled', 'unknown', '']) {
      final value = MapProviderConfig.resolve(mode: mode, tileUrl: valid);
      expect(value.available, isFalse);
      expect(value.tileUrl, isEmpty);
    }
  });
  test('demo has fixed endpoint and attribution; ignores supplied private config', () {
    final value = MapProviderConfig.resolve(mode: 'demo',
      tileUrl: valid, attribution: 'wrong');
    expect(value.available, isTrue);
    expect(value.isDemo, isTrue);
    expect(value.tileUrl, MapProviderConfig.demoTileUrl);
    expect(value.attribution, MapProviderConfig.demoAttribution);
    expect(value.attributionUrl!.scheme, 'https');
  });
  test('configured service must have approval and complete attribution', () {
    expect(configured(valid).available, isTrue);
    expect(configured(valid, approved: false).available, isFalse);
    expect(configured(valid, attribution: ' ').available, isFalse);
    expect(configured(valid, legalUrl: 'http://tiles.example.org/license').available, isFalse);
    expect(configured(valid, legalUrl: 'https://@tiles.example.org/license').available, isFalse);
    expect(configured(valid, legalUrl: 'https://user@tiles.example.org/license').available, isFalse);
  });
  test('reject invalid templates, secrets, non-HTTPS and community endpoint bypass', () {
    for (final url in [
      'http://tiles.example.org/{z}/{x}/{y}.png',
      'https://tiles.example.org/{z}/{x}.png',
      'https://tiles.example.org/{z}/{x}/{y}/{y}.png',
      'https://{z}.tiles.example.org/{x}/{y}.png',
      'https://user:pass@tiles.example.org/{z}/{x}/{y}.png',
      'https://@tiles.example.org/{z}/{x}/{y}.png',
      'https://tiles.example.org/{z}/{x}/{y}.png?token=abc',
      'https://tiles.example.org/{z}/{x}/{y}.png#fragment',
      'https://tiles.example.org/{z}/{x}/{y}/{key}.png',
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      'https://tile.openstreetmap.org./{z}/{x}/{y}.png',
      'https://tiles.example.org/{z}/{x}/{y}.png%3Fkey=abc',
    ]) {
      final value = configured(url);
      expect(value.available, isFalse, reason: url);
      expect(value.tileUrl, isEmpty);
    }
  });
  test('viewports are bounded and nonfinite values cannot enter map domain', () {
    expect(MapViewport.overview.displayable, isTrue);
    expect(const MapViewport(90, 0, 5).displayable, isFalse);
    expect(const MapViewport(0, 190, 5).displayable, isFalse);
    expect(MapViewport.fromCamera(double.nan, 0, 5), isNull);
    expect(MapViewport.fromCamera(0, double.infinity, 5), isNull);
    expect(MapViewport.fromCamera(0, 0, double.infinity), isNull);
    final moved = MapViewport.fromCamera(90, 190, 22)!;
    expect(moved.displayable, isTrue);
    expect(moved.longitude, -170);
    expect(moved.zoom, MapViewport.maxZoom);
    expect(MapViewport.overview.zoomBy(-99).zoom, MapViewport.minZoom);
    expect(MapViewport.overview.zoomBy(99).zoom, MapViewport.maxZoom);
  });
}
