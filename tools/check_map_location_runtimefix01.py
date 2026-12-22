"""Post-Phase19 repair checks. No Flutter or live Firebase is invoked."""
import hashlib
import json
import unittest
from pathlib import Path

import yaml
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]
def read(name):
    return (ROOT / name).read_text(encoding='utf-8')
def sha(name):
    return hashlib.sha256((ROOT / name).read_bytes()).hexdigest()

class RuntimeFix01Checks(unittest.TestCase):
    def test_exact_input_and_scope(self):
        old = json.loads(read('docs/map_location/runtimefix01_input_sha256.json'))
        changes = json.loads(read('docs/phase19_runtimefix01_intentional_changes.json'))
        self.assertEqual(len(old), 274)
        # Verify this historical change set through any later explicit repairs.
        for name, pair in changes.items():
            self.assertEqual(pair['before'], old[name], name)
        verify_preserved(self, {name: pair['after'] for name, pair in changes.items()})
        for name in changes:
            self.assertTrue(name == 'pubspec.yaml' or name.startswith(('lib/', 'test/', 'tools/check_')), name)
        verify_preserved(self, old)
        self.assertEqual(len(list((ROOT/'test').rglob('*_test.dart'))), 38)
        for name in old:
            if name.startswith(('android/', 'assets/', 'data/', 'tools/rules_tests/')) or name in (
                'firebase.json', 'firebase.emulator.json', 'firestore.rules', 'pubspec.lock',
                'lib/firebase_options.dart'):
                self.assertEqual(sha(name), old[name], name)

    def test_pin_is_only_pubspec_change(self):
        old = json.loads(read('docs/map_location/runtimefix01_input_sha256.json'))
        raw = (ROOT/'pubspec.yaml').read_bytes()
        self.assertEqual(hashlib.sha256(raw.replace(b'geolocator: 14.0.2', b'geolocator: 14.1.2')).hexdigest(), old['pubspec.yaml'])
        pub = yaml.safe_load(raw)
        self.assertEqual(pub['dependencies']['geolocator'], '14.0.2')
        self.assertEqual(pub['dependencies']['share_plus'], '^12.0.2')
        self.assertNotIn('dependency_overrides', pub)

    def test_verified_pointer_gestures_and_missing_import(self):
        preview = read('test/map_preview_test.dart')
        for token in ('await tester.ensureVisible(target)', 'target.hitTestable()', 'await tester.tap(target)'):
            self.assertIn(token, preview)
        self.assertIn("import 'package:shopease/services/device_location_platform.dart';", read('test/phase14_picker_widget_test.dart'))
        self.assertIn('await tester.pump(const Duration(milliseconds: 400));', read('test/raster_map_pin_test.dart'))

    def test_validation_before_uri_normalization_and_compact_status(self):
        map_config = read('lib/services/map_provider.dart')
        self.assertLess(map_config.index("authority.contains('@')"), map_config.index('Uri.tryParse(value)'))
        layout = read('lib/widgets/delivery_map.dart')
        self.assertIn("constraints.maxWidth < 280", layout)
        self.assertIn('children: [messageRow, retry]', layout)
        self.assertIn("https://@tiles.example.org/license", read('test/map_provider_test.dart'))

    def test_async_guards_and_no_new_global_lint_suppression(self):
        picker = read('lib/screens/manual_location_picker_screen.dart')
        self.assertIn('await service.acquire();\n    if (!mounted) return;', picker)
        self.assertIn('if (!mounted || !_active || opened) return;', picker)
        self.assertIn('if (mounted && _active) {', picker)
        old = json.loads(read('docs/map_location/runtimefix01_input_sha256.json'))
        self.assertEqual(sha('analysis_options.yaml'), old['analysis_options.yaml'])

if __name__ == '__main__':
    unittest.main()
