"""Phase 13 offline source/provenance checks; not a Flutter or native run."""
import hashlib
import json
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path
import yaml
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / 'docs/map_location'
NS = '{http://schemas.android.com/apk/res/android}name'
TOOLS = '{http://schemas.android.com/tools}node'

def read(name):
    return (ROOT/name).read_text(encoding='utf-8')

class Phase13SourceChecks(unittest.TestCase):
    def test_exact_phase12_input_and_change_chain(self):
        old = json.loads(read('docs/map_location/phase13_input_sha256.json'))
        changes = json.loads(read('docs/phase13_intentional_changes.json'))
        self.assertEqual(len(old), 195)
        self.assertEqual(set(changes), {
            'pubspec.yaml', 'android/app/src/main/AndroidManifest.xml',
            'lib/widgets/settings_section.dart', 'lib/widgets/location_pin_preview.dart',
            'tools/check_baseline.py', 'tools/check_map_location_phase10.py',
            'tools/check_map_location_phase11.py', 'tools/check_map_location_phase12.py'})
        for name, change in changes.items():
            self.assertEqual(old[name], change['before'])
            self.assertNotEqual(change['before'], change['after'])
        verify_preserved(self, old)

    def test_dependency_pin_and_inherited_lock(self):
        pub = yaml.safe_load(read('pubspec.yaml'))
        contract = json.loads(read('docs/map_location/phase10_contract.json'))
        deps = pub['dependencies']
        self.assertEqual(deps['geolocator'], '14.0.2')
        for name, version in contract['candidateDependencies']['11'].items():
            self.assertEqual(deps[name], version)
        self.assertEqual(deps['geocoding'], contract['candidateDependencies']['14']['geocoding'])
        self.assertNotIn('permission_handler', deps)
        self.assertNotIn('dependency_overrides', pub)
        self.assertEqual(pub['version'], '3.1.0+4')
        old = json.loads(read('docs/map_location/phase13_input_sha256.json'))
        self.assertEqual(hashlib.sha256((ROOT/'pubspec.lock').read_bytes()).hexdigest(),
            old['pubspec.lock'])

    def test_android_foreground_permission_and_removal_guards(self):
        manifest = ET.parse(ROOT/'android/app/src/main/AndroidManifest.xml')
        active = {p.get(NS) for p in manifest.findall('uses-permission')
                  if p.get(TOOLS) != 'remove'}
        removed = {p.get(NS) for p in manifest.findall('uses-permission')
                   if p.get(TOOLS) == 'remove'}
        self.assertEqual(active, {'android.permission.INTERNET',
            'android.permission.POST_NOTIFICATIONS', 'android.permission.ACCESS_COARSE_LOCATION',
            'android.permission.ACCESS_FINE_LOCATION'})
        self.assertEqual(removed, {'android.permission.ACCESS_BACKGROUND_LOCATION',
            'android.permission.FOREGROUND_SERVICE_LOCATION'})
        self.assertEqual(manifest.find('application').get(
            '{http://schemas.android.com/apk/res/android}label'), 'ShopEase')
        self.assertFalse(manifest.findall('.//service'))
        for p in (ROOT/'android/app/src').rglob('AndroidManifest.xml'):
            perms = ET.parse(p).findall('uses-permission')
            self.assertFalse(any(e.get(NS) in removed and e.get(TOOLS) != 'remove' for e in perms))

    def test_no_startup_or_map_acquisition(self):
        for p in (ROOT/'lib').rglob('*.dart'):
            rel = str(p.relative_to(ROOT))
            if rel in {'lib/services/geolocator_device_location.dart',
                       'lib/services/location_service.dart',
                       'lib/services/device_location_platform.dart',
                       'lib/screens/device_location_screen.dart',
                       'lib/screens/private_delivery_pin_screen.dart'}:
                continue
            s = p.read_text()
            for token in ('Geolocator.', 'package:geolocator/', 'getPositionStream(',
                          '_location.acquire()'):
                self.assertNotIn(token, s, rel)
        s = read('lib/services/location_service.dart')
        init = s.split('final DeviceLocationPlatform platform;',1)[0]
        self.assertNotIn('platform.checkPermission()', init)
        self.assertNotIn('platform.requestPermission()', init)
        self.assertNotIn('platform.positions(', init)
        lifecycle = s.split('void updateForeground(',1)[1].split('void _endSession',1)[0]
        self.assertNotIn('acquire()', lifecycle)

    def test_permission_flow_and_classification(self):
        s = read('lib/services/location_service.dart')
        self.assertLess(s.index('await platform.isServiceEnabled()'), s.index('await platform.checkPermission()'))
        self.assertLess(s.index('await platform.checkPermission()'), s.index('await platform.requestPermission()'))
        self.assertLess(s.index('await platform.requestPermission()'), s.index('await platform.getPrecision()'))
        self.assertIn('permission == DevicePermission.denied && !_blockedHint', s)
        self.assertIn('permission == DevicePermission.deniedForever', s)
        self.assertIn('permission != DevicePermission.granted', s)
        self.assertIn('if (opened && !location) _blockedHint = false;', s)
        self.assertIn('final stillEnabled = await platform.isServiceEnabled()', s)
        native = read('lib/services/geolocator_device_location.dart')
        for token in ('LocationPermission.whileInUse || LocationPermission.always',
                      'LocationPermission.deniedForever', 'LocationPermission.unableToDetermine',
                      'Geolocator.getLocationAccuracy()', 'DevicePrecision.approximate',
                      'kIsWeb || defaultTargetPlatform == TargetPlatform.android'):
            self.assertIn(token, native)

    def test_one_sample_bounded_timeout_and_cancellation(self):
        s = read('lib/services/location_service.dart')
        for token in ('acquisitionTimeout = const Duration(seconds: 15)',
                      'Timer(acquisitionTimeout', 'platform.positions(acquisitionTimeout).listen(',
                      'if (!result.isCompleted) result.complete(sample)',
                      'return await result.future', 'await _stopPosition()',
                      'subscription.cancel().timeout(platformTimeout)',
                      'if (pending != null && !pending.isCompleted)',
                      'pending.completeError(const _Cancelled())',
                      'unawaited(_stopPosition())', '_cleanupFailed = true'):
            self.assertIn(token, s)
        native = read('lib/services/geolocator_device_location.dart')
        self.assertIn('Geolocator.getPositionStream(locationSettings: LocationSettings(', native)
        self.assertIn('timeLimit: timeout', native)
        self.assertIn('yield* Geolocator.getPositionStream', native)
        self.assertIn('static bool _sampleInUse', native)
        self.assertIn('static bool _promptInUse', native)
        self.assertIn('_sampleInUse = false;', native)
        self.assertIn('_promptInUse = false;', native)
        for forbidden in ('foregroundNotificationConfig:', 'getLastKnownPosition(',
                          'getServiceStatusStream(', 'getCurrentPosition('):
            self.assertNotIn(forbidden, native)

    def test_freshness_exact_coords_and_optional_accuracy(self):
        src = read('lib/models/device_location_fix.dart')
        for token in ('Duration(seconds: 60)', 'Duration(seconds: 5)',
                      'poorAccuracyMeters = 100.0', 'maxAccuracyMeters = 20100000.0',
                      'DeliveryCoordinate.tryCreate(raw.latitude, raw.longitude)',
                      'accuracy.isFinite', 'accuracy > 0 && accuracy <= maxAccuracyMeters',
                      'fix.isFresh(now) ? fix : null', 'precision != DevicePrecision.precise'):
            self.assertIn(token, src)
        for forbidden in ('toStringAsFixed(', 'clamp(', 'toMap(', 'firebase'):
            self.assertNotIn(forbidden, src)

    def test_session_lifecycle_and_generation_guards(self):
        s = read('lib/services/location_service.dart')
        for token in ('session.changes.listen', 'if (!current) _endSession()',
                      'generation != _generation', 'if (!session.isCurrent)',
                      'if (!_foreground)', 'mayBePermissionDialog',
                      'LocationStatus.requestingPermission', '_generation++',
                      '_ended = true', 'LocationStatus.sessionEnded',
                      '_sessionSubscription.cancel()', '_fix = null'):
            self.assertIn(token, s)
        self.assertGreaterEqual(s.count('if (!_active(generation)) return;'), 7)
        screen = read('lib/screens/device_location_screen.dart')
        for token in ('WidgetsBindingObserver', 'WidgetsBinding.instance.addObserver(this)',
                      'WidgetsBinding.instance.removeObserver(this)', 'AppLifecycleState.resumed',
                      'if (didPop) _location.cancel()', '_location.dispose()',
                      'ModalRoute.of(context)?.isCurrent != true'):
            self.assertIn(token, screen)
        session = read('lib/services/firebase_location_session.dart')
        self.assertIn('auth.currentUser?.uid', session)
        self.assertIn('_auth.authStateChanges().map', session)
        self.assertIn('_uid != null && user?.uid == _uid', session)

    def test_preview_manual_fallback_and_privacy(self):
        screen = read('lib/screens/device_location_screen.dart')
        for token in ('device-acquire', 'device-app-settings', 'device-location-settings',
                      'device-manual', 'device-cancel', 'device-clear', 'device-accuracy',
                      'device-permission-precision', 'device-refinement',
                      'Use current location', 'one-time sample', 'not live tracking',
                      'LocationPickerPreviewScreen(config: mapConfig,',
                      'Profile or Checkout', 'Semantics(liveRegion: true',
                      'SingleChildScrollView', 'Theme.of(context)'):
            self.assertIn(token, screen)
        self.assertIn('_location.cancel();', screen.split('Future<void> _manual()',1)[1])
        for name in ('lib/services/location_service.dart',
                     'lib/services/device_location_platform.dart',
                     'lib/services/geolocator_device_location.dart',
                     'lib/models/device_location_fix.dart',
                     'lib/screens/device_location_screen.dart'):
            for token in ('cloud_firestore', 'SharedPreferences', 'geocoding.dart', 'http://',
                         'debugPrint(', 'print(', 'saveProfile(', 'placeOrder('):
                self.assertNotIn(token, read(name), name)

    def test_existing_shopping_rules_map_and_brand_preserved(self):
        old = json.loads(read('docs/map_location/phase13_input_sha256.json'))
        for name in ('firestore.rules','firebase.json','lib/firebase_options.dart','lib/theme/app_theme.dart',
                     'lib/screens/profile_screen.dart','lib/screens/checkout_screen.dart',
                     'lib/screens/product_list_screen.dart','lib/models/delivery_location.dart',
                     'lib/services/manual_pin_selection.dart','lib/screens/manual_location_picker_screen.dart',
                     'lib/screens/location_picker_preview_screen.dart','lib/widgets/map_surface.dart',
                     'lib/widgets/delivery_map.dart','lib/services/order_service.dart',
                     'lib/services/order_notifications.dart','lib/services/cart_service.dart'):
            if name in {'lib/models/delivery_location.dart','lib/services/manual_pin_selection.dart',
                        'lib/screens/manual_location_picker_screen.dart','lib/screens/location_picker_preview_screen.dart',
                        'lib/widgets/delivery_map.dart','firestore.rules','lib/screens/profile_screen.dart',
                        'lib/screens/product_list_screen.dart','lib/screens/checkout_screen.dart',
                        'lib/widgets/map_surface.dart','lib/services/cart_service.dart'}:
                verify_preserved(self, {name: old[name]})
            else:
                verify_preserved(self, {name: old[name]})
        s = read('lib/widgets/settings_section.dart')
        for key in ('map-preview','location-picker','device-location','dark-mode','share','support','logout'):
            self.assertIn('settings-'+key, s)
        self.assertIn('DeviceLocationScreen.live(session: session)', s)

    def test_test_sources_and_documentation(self):
        for name in ('test/device_location_fix_test.dart',
                     'test/location_service_test.dart', 'test/device_location_screen_test.dart',
                     'test/support/fake_device_location.dart',
                     'MAP_LOCATION_PHASE13.md','docs/map_location/PHASE13_IMPLEMENTATION.md',
                     'docs/map_location/PHASE13_TEST_REPORT.md'):
            self.assertTrue((ROOT/name).is_file(), name)
        self.assertIn('cancellations++', read('test/support/fake_device_location.dart'))
        self.assertIn('platform.permissionReply', read('test/location_service_test.dart'))
        self.assertIn('session.end()', read('test/location_service_test.dart'))
        self.assertIn('AppLifecycleState.paused', read('test/device_location_screen_test.dart'))

if __name__ == '__main__':
    unittest.main(verbosity=2)
