"""Offline verification of the narrow Runtime Fix 04 patch."""
import hashlib
import json
from pathlib import Path
import unittest
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

def sha(name):
    return hashlib.sha256((ROOT / name).read_bytes()).hexdigest()

class RuntimeFix04Checks(unittest.TestCase):
    def test_exact_predecessor_and_scope(self):
        old = json.loads(read('docs/map_location/runtimefix04_input_sha256.json'))
        changes = json.loads(read('docs/phase19_runtimefix04_intentional_changes.json'))
        self.assertEqual(len(old), 311)
        self.assertEqual(set(changes), {
            'lib/services/location_service.dart', 'lib/screens/checkout_screen.dart',
            'test/product_catalogue_test.dart', 'test/location_service_test.dart',
            'tools/check_map_location_runtimefix03.py',
        })
        self.assertEqual({p for p, digest in old.items() if sha(p) != digest}, set(changes))
        for p, pair in changes.items():
            self.assertEqual(pair, {'before': old[p], 'after': sha(p)})
        verify_preserved(self, old)

    def test_permission_interface_safe_cast(self):
        source = read('lib/services/location_service.dart')
        self.assertIn('return device is PositionPermissionPlatform &&\n        (device as PositionPermissionPlatform).permissionViaPosition;', source)
        self.assertNotIn('&& device.permissionViaPosition', source)
        tests = read('test/location_service_test.dart')
        self.assertIn('expect(location.usesBrowserPermission, isFalse);', tests)
        self.assertIn('expect(location.usesBrowserPermission, isTrue);', tests)

    def test_checkout_guard_and_catalogue_test(self):
        source = read('lib/screens/checkout_screen.dart')
        self.assertIn('ModalRoute.of(context)?.isCurrent != true) {\n      return;\n    }\n    final generation = _scopeGeneration;', source)
        test = read('test/product_catalogue_test.dart')
        scroll = test.split('await tester.scrollUntilVisible(last, 250,', 1)[1].split("test('existing demo variants", 1)[0]
        self.assertLess(scroll.index('await tester.pumpAndSettle();'), scroll.index('expect(last.hitTestable(), findsOneWidget);'))
        self.assertIn('await tester.tap(last);', scroll)
        self.assertIn("expect(repo.requestedId, 'p14');", scroll)

if __name__ == '__main__':
    unittest.main()
