"""Phase 18 offline security, provenance and regression checks.

These exercise source/configuration and the established Python schema oracle,
not a Flutter build, actual Firebase Rules execution or device measurement.
"""
import hashlib
import json
import math
from pathlib import Path
import re
import unittest
import xml.etree.ElementTree as ET
import yaml
from preserved_files import verify_preserved
from check_map_location_phase10 import (pin, bound_pin, profile, core_location_valid,
    order_pin_write_allowed, profile_pin_usable, profile_pin_transition_allowed)

ROOT = Path(__file__).resolve().parents[1]
ANDROID = '{http://schemas.android.com/apk/res/android}'
TOOLS = '{http://schemas.android.com/tools}'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def sha(path):
    return hashlib.sha256((ROOT / path).read_bytes()).hexdigest()


class Phase18Audit(unittest.TestCase):
    def test_exact_input_and_authorized_change_chain(self):
        old = json.loads(read('docs/map_location/phase18_input_sha256.json'))
        change = json.loads(read('docs/phase18_intentional_changes.json'))
        self.assertEqual(len(old), 255)
        self.assertEqual(set(change), {
            'android/app/src/main/AndroidManifest.xml', 'firestore.rules', 'lib/main.dart',
            'lib/screens/cart_screen.dart', 'lib/screens/delivery_address_review_screen.dart',
            'lib/screens/device_location_screen.dart', 'lib/screens/location_picker_preview_screen.dart',
            'lib/screens/manual_location_picker_screen.dart', 'lib/screens/map_preview_screen.dart',
            'lib/screens/product_list_screen.dart', 'lib/screens/profile_screen.dart',
            'lib/services/cart_service.dart', 'lib/services/location_service.dart',
            'lib/widgets/delivery_map.dart', 'lib/widgets/map_surface.dart',
            'lib/widgets/order_destination_section.dart', 'lib/widgets/settings_section.dart',
            'test/support/fake_device_location.dart',
            'tools/check_map_location_phase11.py', 'tools/check_map_location_phase12.py',
            'tools/check_map_location_phase13.py', 'tools/check_map_location_phase14.py',
            'tools/check_map_location_phase15.py', 'tools/check_map_location_phase16.py',
            'tools/check_map_location_phase17.py', 'tools/check_phase01b.py',
            'tools/check_phase05.py', 'tools/check_phase06.py', 'tools/check_phase07.py',
            'tools/check_phase09.py', 'tools/rules_tests/rules.test.mjs',
        })
        for path, pair in change.items():
            self.assertEqual(old[path], pair['before'], path)
            self.assertNotEqual(pair['before'], pair['after'], path)
        verify_preserved(self, old)

    def test_legacy_commerce_and_identity_files_still_byte_identical(self):
        old = json.loads(read('docs/map_location/phase18_input_sha256.json'))
        exact = ('lib/models/order.dart', 'lib/models/order_history.dart',
                 'lib/models/user_profile.dart', 'lib/models/delivery_location.dart',
                 'lib/models/profile_location_binding.dart', 'lib/models/device_location_fix.dart',
                 'lib/services/order_service.dart', 'lib/services/order_history_service.dart',
                 'lib/services/profile_service.dart', 'lib/services/notifying_order_repository.dart',
                 'lib/services/order_notifications.dart', 'lib/services/android_order_notifications.dart',
                 'lib/services/native_address_geocoder.dart', 'lib/services/geolocator_device_location.dart',
                 'lib/services/address_lookup_controller.dart', 'lib/screens/checkout_screen.dart',
                 'lib/screens/order_detail_screen.dart', 'lib/screens/orders_screen.dart',
                 'lib/screens/main_navigation_host.dart', 'lib/screens/home_screen.dart',
                 'lib/screens/product_catalogue.dart', 'lib/screens/product_detail_screen.dart',
                 'lib/screens/login_screen.dart', 'lib/screens/sign_up_screen.dart',
                 'lib/theme/app_theme.dart', 'lib/services/settings_service.dart',
                 'lib/firebase_options.dart', 'firebase.json', 'firebase.emulator.json',
                 'android/app/google-services.json', 'android/app/build.gradle.kts',
                 'pubspec.yaml', 'pubspec.lock')
        for path in exact:
            if path == 'pubspec.yaml':
                # Phase 19 changes version only; its exact byte delta is covered separately.
                verify_preserved(self, {path: old[path]})
            else:
                verify_preserved(self, {path: old[path]})
        self.assertEqual(yaml.safe_load(read('pubspec.yaml'))['version'], '3.1.0+4')

    def test_android_permissions_and_backup_exclusion_are_valid_xml(self):
        root = ET.fromstring(read('android/app/src/main/AndroidManifest.xml'))
        active = {n.attrib[ANDROID+'name'] for n in root.findall('uses-permission')
                  if n.attrib.get(TOOLS+'node') != 'remove'}
        self.assertEqual(active, {'android.permission.INTERNET',
            'android.permission.POST_NOTIFICATIONS', 'android.permission.ACCESS_COARSE_LOCATION',
            'android.permission.ACCESS_FINE_LOCATION'})
        removed = {n.attrib[ANDROID+'name'] for n in root.findall('uses-permission')
                   if n.attrib.get(TOOLS+'node') == 'remove'}
        self.assertTrue({'android.permission.ACCESS_BACKGROUND_LOCATION',
                         'android.permission.FOREGROUND_SERVICE_LOCATION'} <= removed)
        app = root.find('application')
        self.assertEqual(app.attrib[ANDROID+'allowBackup'], 'false')
        self.assertEqual(app.attrib[ANDROID+'fullBackupContent'], 'false')
        self.assertEqual(app.attrib[ANDROID+'dataExtractionRules'],
                         '@xml/shopease_data_extraction_rules')
        policy = ET.fromstring(read('android/app/src/main/res/xml/shopease_data_extraction_rules.xml'))
        self.assertEqual(policy.tag, 'data-extraction-rules')
        domains = {'root','file','database','sharedpref','external','device_root',
                   'device_file','device_database','device_sharedpref'}
        for mode in ('cloud-backup','device-transfer'):
            items = policy.find(mode).findall('exclude')
            self.assertEqual({i.attrib['domain'] for i in items}, domains)
            self.assertTrue(all(i.attrib['path'] == '.' for i in items))

    def test_sensitive_firestore_disk_cache_disabled_before_widget_startup(self):
        main = read('lib/main.dart')
        flag = 'FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false)'
        self.assertIn(flag, main)
        self.assertLess(main.index('await Firebase.initializeApp'), main.index(flag))
        self.assertLess(main.index(flag), main.index('runApp('))
        self.assertNotIn('clearPersistence(', main)  # no destructive cache/write-queue reset
        self.assertNotIn('enablePersistence(', main)

    def test_private_tiles_never_use_builtin_persistent_cache(self):
        source = read('lib/widgets/map_surface.dart')
        self.assertRegex(source, r'cachingProvider: config\.isDemo\s*\? BuiltInMapCachingProvider\.getOrCreateInstance\([\s\S]+?\)\s*:\s*DisabledMapCachingProvider\(\)')
        for token in ('maxCacheSize: MapProviderConfig.cacheSizeBytes', 'abortObsoleteRequests: true',
                      'panBuffer: 0', 'keepBuffer: 1', 'silenceExceptions: false',
                      'errorTileCallback:', '_controller.dispose()', 'widget.tile.removeListener(_check)'):
            self.assertIn(token, source)
        self.assertNotIn('overrideFreshAge:', source)

    def test_map_lifecycle_generation_and_duplicate_gate(self):
        source = read('lib/widgets/delivery_map.dart')
        for token in ('with WidgetsBindingObserver', 'WidgetsBinding.instance.addObserver(this)',
                      'WidgetsBinding.instance.removeObserver(this)', 'AppLifecycleState.inactive',
                      'if (!foreground)', '_timer?.cancel()', '_generation++',
                      '_consented = false', '_port = null', '_viewport = MapViewport.overview',
                      'if (!_available || !_consented) return _gate(context);',
                      'if (_consented && !_failed && !_timedOut) return;',
                      'mounted && _available && _consented && generation == _generation',
                      'Map paused', 'Return to ShopEase and open the map again.'):
            self.assertIn(token, source)
        lifecycle = source.split('void didChangeAppLifecycleState', 1)[1].split('void didUpdateWidget', 1)[0]
        self.assertNotIn('_begin()', lifecycle)
        self.assertIn('destinationIsActive: () => _active',
                      read('lib/screens/manual_location_picker_screen.dart'))

    def test_large_text_and_compact_map_controls_bounded(self):
        source = read('lib/widgets/delivery_map.dart')
        self.assertIn('child: Wrap(children: [', source)
        self.assertIn('Positioned(top: 8, right: 8, left: 8', source)
        self.assertEqual(source.count('maxHeight: constraints.maxHeight * 0.30'), 2)
        self.assertIn('SingleChildScrollView(child: _status(context))', source)
        self.assertIn('Semantics(liveRegion: true', source)
        self.assertIn("scrollable: true", read('lib/widgets/order_destination_section.dart'))
        self.assertIn('Theme.of(context).colorScheme', source)

    def test_recheck_permission_before_starting_one_sample(self):
        src = read('lib/services/location_service.dart')
        check = src.index('final permissionNow = await platform.checkPermission()')
        sample = src.index('final raw = await _readSinglePosition()', check)
        browser = src.split('if (usesBrowserPermission) {', 1)[1].split('if (permission == DevicePermission.denied &&', 1)[0]
        self.assertIn('if (permission == DevicePermission.deniedForever)', browser)
        self.assertEqual(browser.count('_readSinglePosition()'), 1)
        self.assertNotIn('requestPermission()', browser)
        self.assertLess(check, sample)
        self.assertIn('if (!_active(generation)) return;', src[check:sample])
        self.assertIn('if (permissionNow != DevicePermission.granted)', src[check:sample])
        self.assertNotIn('requestPermission()', src[check:sample])
        self.assertIn('await subscription.cancel().timeout(platformTimeout)', src)
        self.assertIn('session.changes.listen', src)

    def test_session_owned_cart_and_settings_routes_cancel_stale_results(self):
        cart = read('lib/screens/cart_screen.dart')
        host = read('lib/screens/product_list_screen.dart')
        for token in ('_sessionEnded = true', '_cart = Future.value(CartContents([]))',
                      'session?.changes.listen', 'if (!current) _endSession();',
                      'if (!mounted || !_sessionCurrent) return;',
                      'if (_busy || !_sessionCurrent) return;', 'locationSession: session',
                      'body: SafeArea(child: !_sessionCurrent', 'changes.cancel()'):
            self.assertIn(token, cart)
        for token in ('final cart = _cart;', 'final profileRepository = _profileRepository;',
                      'final locationSession = _profileLocationSession;',
                      'sessionIsCurrent: () => locationSession.isCurrent && !_redirecting && !_loggingOut'):
            self.assertIn(token, host)
        settings = read('lib/widgets/settings_section.dart')
        self.assertIn('widget.locationSession?.isCurrent ?? true', settings)
        self.assertIn('MapPreviewScreen(session: session)', settings)
        self.assertIn('LocationPickerPreviewScreen(liveAssistance: true, session: session)', settings)
        self.assertIn('DeviceLocationScreen.live(session: session)', settings)
        self.assertIn('OrderSessionGuard(session: session', read('lib/screens/map_preview_screen.dart'))
        review = read('lib/screens/delivery_address_review_screen.dart')
        self.assertIn('oldWidget.coordinate != widget.coordinate', review)
        self.assertRegex(review, r'if \(!_active\)\s*\{\s*return const Center')
        diag = read('lib/screens/device_location_screen.dart')
        self.assertIn('session: session ?? FirebaseLocationSession.capture()', diag)
        self.assertIn('_routeEnded = true;', diag)

    def test_bounded_concurrent_cart_reads_and_order_transaction_retained(self):
        cart = read('lib/services/cart_service.dart')
        helper = read('lib/utils/bounded_async.dart')
        self.assertIn('snapshot.docs, maxConcurrent: 12', cart)
        self.assertIn('beforeBatch: () => _checkSession(user.uid)', cart)
        self.assertIn('Future.wait([', helper)
        self.assertIn('start += maxConcurrent', helper)
        self.assertIn('beforeBatch();', helper)
        self.assertIn('return results;', helper)
        self.assertIn('Source.server', cart)
        old = json.loads(read('docs/map_location/phase18_input_sha256.json'))
        self.assertEqual(sha('lib/services/order_service.dart'), old['lib/services/order_service.dart'])

    def test_reference_rules_owner_legacy_optional_and_immutable(self):
        rules = read('firestore.rules')
        for token in ('request.auth != null && request.auth.uid == uid',
                      "pin.keys().hasAll(['latitude', 'longitude', 'source'])",
                      'pin.latitude >= -90 && pin.latitude <= 90',
                      'pin.longitude >= -180 && pin.longitude <= 180',
                      "pin.source in ['manualPin', 'device']",
                      "pin.accuracyMeters > 0 && pin.accuracyMeters <= 20100000",
                      "!request.resource.data.diff(resource.data).affectedKeys().hasAny(['deliveryLocation'])",
                      "validProfileLocation(request.resource.data)",
                      "!('addressBinding' in delivery.deliveryLocation)"):
            self.assertIn(token, rules)
        order = rules.split('match /orders/{orderId}', 1)[1].split('match /cart/{productId}', 1)[0]
        for field in ('name','city','address'):
            self.assertIn(f'delivery.{field}.trim().size() > 0', order)
        self.assertIn('allow read: if owner(uid)', order)
        self.assertIn('allow create: if owner(uid)', order)
        self.assertNotRegex(order, r'allow\s+(update|delete|write)')
        self.assertNotIn('firestore', json.loads(read('firebase.json')))
        self.assertEqual(json.loads(read('firebase.emulator.json'))['emulators']['firestore'],
                         {'host': '127.0.0.1', 'port': 8080})

    def test_reference_oracle_boundary_and_presence_matrix(self):
        # This is a schema oracle, not a substitute for the actual Rules emulator.
        for lat in [-90, -85.05112878, -0.0, 0.0, 85.05112878, 90]:
            for lng in [-180, 0, 180]:
                self.assertTrue(core_location_valid(pin(latitude=lat, longitude=lng)))
        for value in [math.nan, math.inf, -math.inf, True, '30', None, [], {}]:
            self.assertFalse(core_location_valid(pin(latitude=value)))
            self.assertFalse(core_location_valid(pin(longitude=value)))
            self.assertFalse(core_location_valid(pin(source='device', accuracyMeters=value)))
        self.assertTrue(order_pin_write_allowed({}))
        self.assertFalse(order_pin_write_allowed({'deliveryLocation': None}))
        original = profile(deliveryLocation=bound_pin())
        modified = {**original, 'address': 'Different synthetic street'}
        self.assertTrue(profile_pin_transition_allowed(original, modified))
        self.assertFalse(profile_pin_usable(modified))

    def test_no_app_owned_log_of_private_data_and_external_url_scope(self):
        for path in (ROOT / 'lib').rglob('*.dart'):
            self.assertNotRegex(path.read_text(encoding='utf-8'),
                r'\b(?:print|debugPrint|developer\.log)\s*\(', str(path))
        ext = read('lib/services/destination_maps.dart')
        self.assertIn("Uri.https('www.google.com', '/maps/search/'", ext)
        self.assertNotIn('origin=', ext)
        self.assertNotIn('maps/dir/', ext)
        self.assertNotIn('currentPosition', ext)

    def test_new_runtime_and_emulator_cases_are_present(self):
        tests = read('test/phase18_hardening_test.dart')
        self.assertEqual(tests.count("test('"), 6)
        self.assertEqual(tests.count("testWidgets('"), 10)  # light/dark loop adds one
        for token in ('DisabledMapCachingProvider', 'RevokedWhileChecking',
                      'AppLifecycleState.paused', 'AppLifecycleState.inactive',
                      'TextScaler.linear', 'Size(200, 340)', 'session.end()',
                      'cart.pendingWrite!.complete()', 'FakeLocationSession',
                      'geocoder.finish', 'mapInBatches<int, int>'):
            self.assertIn(token, tests)
        rules = read('tools/rules_tests/rules.test.mjs')
        self.assertEqual(rules.count("\ntest('"), 19)
        for token in ('demo-shopease-a3', '127.0.0.1:8080',
                      'other accounts cannot query the collection',
                      'must contain nonblank text', 'cannot rewrite history'):
            self.assertIn(token, rules)
        for path in ('MAP_LOCATION_PHASE18.md', 'docs/map_location/PHASE18_AUDIT.md',
                     'docs/map_location/PHASE18_TEST_REPORT.md'):
            self.assertTrue((ROOT / path).is_file(), path)


if __name__ == '__main__':
    unittest.main(verbosity=2)
