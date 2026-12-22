#!/usr/bin/env python3
"""Offline configuration and source-contract checks; not a Dart compiler.
Requires Python 3 and PyYAML. Run from any working directory.
"""
import json
import re
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path
import yaml

ROOT = Path(__file__).resolve().parents[1]
ANDROID = ROOT / 'android/app/src/main'
NS = '{http://schemas.android.com/apk/res/android}'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class BaselineChecks(unittest.TestCase):
    def test_configuration_parses(self):
        for path in ROOT.rglob('*.xml'):
            ET.parse(path)
        for path in ROOT.rglob('*.json'):
            json.loads(path.read_text())
        for path in ['pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml', '.metadata']:
            self.assertIsInstance(yaml.safe_load(read(path)), dict)

    def test_firebase_project_identity(self):
        google = json.loads(read('android/app/google-services.json'))
        config = json.loads(read('firebase.json'))['flutter']['platforms']
        android = config['android']['default']
        self.assertEqual(google['project_info']['project_id'], 'shopease-20cd4')
        self.assertEqual(android['projectId'], google['project_info']['project_id'])
        client = google['client'][0]['client_info']
        self.assertEqual(android['appId'], client['mobilesdk_app_id'])
        self.assertIn(android['appId'], read('lib/firebase_options.dart'))
        self.assertIn(config['dart']['lib/firebase_options.dart']['configurations']['web'], read('lib/firebase_options.dart'))

    def test_android_package_identity(self):
        client = json.loads(read('android/app/google-services.json'))['client'][0]['client_info']
        package = client['android_client_info']['package_name']
        self.assertEqual(package, 'com.example.assignment1')
        gradle = read('android/app/build.gradle.kts')
        for field in ['applicationId', 'namespace']:
            self.assertIn(f'{field} = "{package}"', gradle)
        self.assertIn(f'package {package}', read('android/app/src/main/kotlin/com/example/assignment1/MainActivity.kt'))

    def test_release_internet_and_launcher(self):
        manifest = ET.parse(ANDROID / 'AndroidManifest.xml').getroot()
        self.assertIn('android.permission.INTERNET', [p.get(NS+'name') for p in manifest.findall('uses-permission')])
        self.assertEqual(manifest.find('application').get(NS+'label'), 'ShopEase')
        self.assertEqual(manifest.find('application/activity').get(NS+'name'), '.MainActivity')

    def test_launcher_and_native_resources(self):
        for density in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']:
            path = ANDROID / f'res/mipmap-{density}/ic_launcher.png'
            self.assertTrue(path.read_bytes().startswith(b'\x89PNG\r\n\x1a\n'))
        for directory in ['values', 'values-night']:
            styles = ET.parse(ANDROID / f'res/{directory}/styles.xml').getroot()
            self.assertTrue({'LaunchTheme', 'NormalTheme'}.issubset({s.get('name') for s in styles.findall('style')}))

    def test_sdk_and_direct_dependencies(self):
        pub = yaml.safe_load(read('pubspec.yaml'))
        lock = yaml.safe_load(read('pubspec.lock'))
        self.assertEqual(pub['name'], 'shopease')
        self.assertEqual(pub['environment']['sdk'], lock['sdks']['dart'])
        self.assertEqual(pub['version'], '3.1.0+4')
        for group in ['dependencies', 'dev_dependencies']:
            for name in pub[group]:
                # Phases 05–06 and Map Phases 11/13/14 add declared dependencies;
                # the original distributed lock is kept until a real Flutter
                # solver is available. Verify all locked dependencies, and
                # explicitly validate the exact new map pins when installed.
                pending = {'shared_preferences', 'share_plus', 'url_launcher',
                           'flutter_local_notifications', 'flutter_map', 'latlong2', 'geolocator', 'geocoding'}
                if name in pending and name not in lock['packages']:
                    if name in {'flutter_map', 'latlong2', 'geolocator', 'geocoding'}:
                        self.assertEqual(pub[group][name], {
                            'flutter_map': '8.3.2', 'latlong2': '0.9.1', 'geolocator': '14.0.2', 'geocoding': '5.0.1'}[name])
                    continue
                if name in {'flutter_map', 'latlong2', 'geolocator', 'geocoding'}:
                    self.assertEqual(lock['packages'][name]['version'], pub[group][name])
                self.assertIn(name, lock['packages'])
                self.assertTrue(lock['packages'][name]['dependency'].startswith('direct'))

    def test_dart_import_paths(self):
        for path in list((ROOT/'lib').rglob('*.dart')) + list((ROOT/'test').rglob('*.dart')):
            for uri in re.findall(r"^import ['\"]([^'\"]+)['\"]", path.read_text(), re.M):
                if uri.startswith('package:shopease/'):
                    target = ROOT / 'lib' / uri.removeprefix('package:shopease/')
                elif ':' not in uri:
                    target = path.parent / uri
                else:
                    continue
                self.assertTrue(target.is_file(), f'{path}: {uri}')

    def test_authentication_source_contract(self):
        login = read('lib/screens/login_screen.dart')
        signup = read('lib/screens/sign_up_screen.dart')
        splash = read('lib/screens/splash_screen.dart')
        landing = read('lib/screens/product_list_screen.dart')
        for needle in ['signInWithEmailAndPassword', 'sendPasswordResetEmail', 'Password reset link sent', 'AuthValidators.email', 'if (!mounted) return;']:
            self.assertIn(needle, login)
        for needle in ['createUserWithEmailAndPassword', "collection('users').doc(user.uid)", "'createdAt': FieldValue.serverTimestamp()", 'AuthValidators.confirmPassword', 'if (!mounted) return;']:
            self.assertIn(needle, signup)
        self.assertIn('currentUser', splash)
        self.assertIn('_navigationTimer?.cancel()', splash)
        self.assertIn('signOut()', landing)
        self.assertIn('pushAndRemoveUntil', landing)
        self.assertIn('home: HomeScreen(', landing)
        self.assertIn('ProductCatalogue(', read('lib/screens/home_screen.dart'))
        self.assertIn("collection('users').doc(user.uid).snapshots()", landing)

    def test_reference_rules_not_configured_for_deployment(self):
        rules = read('firestore.rules')
        self.assertIn('request.auth.uid == uid', rules)
        self.assertIn('request.auth != null', rules)
        self.assertNotIn('firestore', json.loads(read('firebase.json')))

    def test_brand_and_navigation_entry(self):
        main = read('lib/main.dart')
        theme = read('lib/theme/app_theme.dart')
        for needle in ['0xFF172A5A', '0xFFF4AB3E', 'useMaterial3: true']:
            self.assertIn(needle, theme)
        for needle in ['Firebase.initializeApp', 'this.home = const SplashScreen()', 'home: child']:
            self.assertIn(needle, main)


if __name__ == '__main__':
    unittest.main(verbosity=2)
