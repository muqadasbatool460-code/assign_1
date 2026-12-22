"""Offline source/provenance checks. Not Flutter execution or map-network tests."""
from hashlib import sha256
from pathlib import Path
import json
import re
import unittest
import xml.etree.ElementTree as ET
import yaml
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / 'docs/map_location'

def read(path):
    return (ROOT/path).read_text(encoding='utf-8')

class Phase11SourceChecks(unittest.TestCase):
    def test_exact_input_preserved_except_documented_change_chain(self):
        manifest = json.loads(read('docs/map_location/phase11_input_sha256.json'))
        self.assertEqual(len(manifest), 168)
        actual = json.loads(read('docs/phase11_intentional_changes.json'))
        self.assertEqual(set(actual), {
            'pubspec.yaml', 'lib/widgets/settings_section.dart',
            'tools/check_map_location_phase10.py', 'tools/check_baseline.py'})
        for name, hashes in actual.items():
            self.assertEqual(hashes['before'], manifest[name])
            self.assertNotEqual(hashes['before'], hashes['after'])
        verify_preserved(self, manifest)

    def test_direct_map_versions_only_and_unchanged_distributed_lock(self):
        pub = yaml.safe_load(read('pubspec.yaml'))
        deps = pub['dependencies']
        self.assertEqual(deps['flutter_map'], '8.3.2')
        self.assertEqual(deps['latlong2'], '0.9.1')
        self.assertNotIn('dependency_overrides', pub)
        self.assertEqual(deps['geolocator'], '14.0.2')
        self.assertEqual(deps['geocoding'], '5.0.1')
        self.assertEqual(pub['version'], '3.1.0+4')
        old = json.loads(read('docs/map_location/phase11_input_sha256.json'))
        self.assertEqual(sha256((ROOT/'pubspec.lock').read_bytes()).hexdigest(), old['pubspec.lock'])

    def test_provider_configuration_and_fail_closed(self):
        c = read('lib/services/map_provider.dart')
        for token in ('SHOPEASE_MAP_MODE', "defaultValue: kIsWeb && kDebugMode ? 'demo' : 'disabled'",
                      'SHOPEASE_TILE_URL_TEMPLATE', 'SHOPEASE_TILE_ATTRIBUTION',
                      'SHOPEASE_TILE_ATTRIBUTION_URL', 'SHOPEASE_TILE_PROVIDER_APPROVED',
                      'if (!approved)', "uri.scheme != 'https'", 'uri.hasQuery',
                      'uri.hasFragment', 'uri.userInfo.isNotEmpty',
                      "host.endsWith('.openstreetmap.org')", 'token.allMatches(template).length != 1'):
            self.assertIn(token,c)
        self.assertIn('https://tile.openstreetmap.org/{z}/{x}/{y}.png',c)
        self.assertIn('© OpenStreetMap contributors',c)

    def test_privacy_and_network_consent_gate(self):
        ui = read('lib/widgets/delivery_map.dart')
        self.assertIn('if (!_available || !_consented) return _gate(context);',ui)
        self.assertIn('onPressed: _begin',ui)
        self.assertIn('widget.surfaceBuilder(context, spec)',ui)
        self.assertIn('Not a delivery location',ui)
        self.assertIn('_consented = false',ui)
        self.assertIn('Do not navigate',read('lib/services/map_provider.dart'))

    def test_surface_adapter_tile_cache_controls_and_error_observation(self):
        src = read('lib/widgets/map_surface.dart')
        for token in ('FlutterMap(', 'NetworkTileProvider(', 'MapController()',
                      'BuiltInMapCachingProvider.getOrCreateInstance(',
                      'maxCacheSize: MapProviderConfig.cacheSizeBytes',
                      "'User-Agent': MapProviderConfig.userAgent",
                      'attemptDecodeOfHttpErrorResponses: false',
                      'abortObsoleteRequests: true', 'panBuffer: 0',
                      'retinaMode: false', 'EvictErrorTileStrategy.dispose',
                      'errorTileCallback:', 'tileBuilder:', 'loadFinishedAt == null',
                      'onPositionChanged:', '_controller.move(', '_controller.dispose()',
                      'widget.tile.removeListener(_check)'):
            self.assertIn(token,src)
        self.assertNotIn('overrideFreshAge:',src)

    def test_loading_retry_attempt_generation_and_cleanup(self):
        ui = read('lib/widgets/delivery_map.dart')
        for token in ('Timer(widget.loadTimeout', 'generation == _generation',
                      '_timer?.cancel()', 'final generation = ++_generation',
                      'map-surface-$generation', 'map-retry', 'Map ready',
                      'Loading map…', 'Some tiles failed', 'if (ok && !_loaded)',
                      'if (!_current(generation)) return;', 'initialViewport: _viewport'):
            self.assertIn(token,ui)

    def test_ui_accessibility_theme_and_existing_settings(self):
        ui = read('lib/widgets/delivery_map.dart')
        for token in ('Theme.of(context).colorScheme', 'Semantics(liveRegion: true',
                      "tooltip: 'Zoom out'", "tooltip: 'Zoom in'", "'Reset map view'",
                      'map-attribution', 'Expanded(child: ClipRect', 'Wrap(alignment:'):
            self.assertIn(token, ui)
        settings = read('lib/widgets/settings_section.dart')
        for name in ('dark-mode','share','support','logout','map-preview'):
            self.assertIn(f'settings-{name}', settings)
        self.assertIn('MapPreviewScreen(session: session)', settings)
        self.assertIn('onTap: active ?',settings)

    def test_no_location_or_firebase_in_map_runtime(self):
        for p in ('lib/services/map_provider.dart','lib/widgets/map_surface.dart',
                  'lib/widgets/delivery_map.dart','lib/screens/map_preview_screen.dart'):
            text = read(p)
            for forbidden in ('cloud_firestore','firebase_auth','geolocator','geocoding',
                              'getCurrentPosition','requestPermission','SharedPreferences'):
                self.assertNotIn(forbidden, text, p)
        ns = '{http://schemas.android.com/apk/res/android}name'
        remove = '{http://schemas.android.com/tools}node'
        allowed = {'android.permission.ACCESS_COARSE_LOCATION', 'android.permission.ACCESS_FINE_LOCATION'}
        for p in (ROOT/'android/app/src').rglob('AndroidManifest.xml'):
            active = {e.attrib.get(ns, '') for e in ET.parse(p).findall('uses-permission')
                      if e.attrib.get(remove) != 'remove'}
            self.assertTrue({name for name in active if 'LOCATION' in name}.issubset(allowed))

    def test_test_sources_have_fake_surface_and_memory_tile_renderer(self):
        widgets = read('test/map_preview_test.dart')
        self.assertIn('class FakeMap',widgets)
        self.assertIn('old.onTileResult(true)',widgets)
        self.assertIn('setSurfaceSize',widgets)
        integration = read('test/raster_map_surface_test.dart')
        self.assertIn('class MemoryTiles extends TileProvider',integration)
        self.assertIn('tileProviderFactory: (_) => tiles',integration)
        self.assertIn('tester.drag(find.byType(FlutterMap)',integration)
        self.assertIn('controller!.move(',integration)
        self.assertIn('test(',read('test/map_provider_test.dart'))

    def test_documentation_and_no_build_artifacts(self):
        for p in ('MAP_LOCATION_PHASE11.md',
                  'docs/map_location/PHASE11_IMPLEMENTATION.md',
                  'docs/map_location/PHASE11_TEST_REPORT.md',
                  'docs/map_location/phase11_input_sha256.json'):
            self.assertTrue((ROOT/p).is_file(),p)
        for p in ROOT.rglob('*'):
            if p.is_file():
                self.assertNotIn(p.suffix.lower(), {'.apk','.jks','.keystore','.p12'})

if __name__ == '__main__':
    unittest.main(verbosity=2)
