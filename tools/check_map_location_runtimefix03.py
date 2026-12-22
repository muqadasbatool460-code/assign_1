"""Runtime Fix 03 offline preservation, catalogue, privacy and repair tests."""
import contextlib
import hashlib
import io
import json
from pathlib import Path
import runpy
import sys
import unittest
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from repair_shopease_catalogue import repair_plan, parse_price, audit

def read(name):
    return (ROOT/name).read_text(encoding='utf-8')
def sha(name):
    return hashlib.sha256((ROOT/name).read_bytes()).hexdigest()

class Reference:
    def __init__(self, snapshot, db):
        self.snapshot, self.db = snapshot, db
    def update(self, changes, *, option):
        assert option == self.snapshot.update_time
        self.db.writes.append((self.snapshot.id, dict(changes)))
        self.snapshot.data.update(changes)

class Snapshot:
    def __init__(self, id, data, db):
        self.id, self.data, self.update_time = id, dict(data), object()
        self.reference = Reference(self, db)
    def to_dict(self):
        return dict(self.data)

class FakeDatabase:
    def __init__(self, rows):
        self.writes = []
        self.snapshots = [Snapshot(id, data, self) for id, data in rows]
    def collection(self, name):
        assert name == 'products'
        return self
    def stream(self):
        return iter(self.snapshots)
    def write_option(self, *, last_update_time):
        return last_update_time

class RuntimeFix03Checks(unittest.TestCase):
    def test_predecessor_scope_and_protected_files(self):
        old = json.loads(read('docs/map_location/runtimefix03_input_sha256.json'))
        changes = json.loads(read('docs/phase19_runtimefix03_intentional_changes.json'))
        self.assertEqual(len(old), 288)
        self.assertEqual({name for name, digest in old.items() if sha(name) != digest}, set(changes))
        for name, pair in changes.items():
            self.assertEqual(pair['before'], old[name])
            self.assertNotEqual(pair['before'], pair['after'])
            verify_preserved(self, {name: pair['after']})
            self.assertTrue(name.startswith(('lib/', 'test/', 'tools/check_')) or
                name in ('Run_ShopEase_Chrome.cmd', 'seed_shopease_15.py'), name)
        verify_preserved(self, old)
        for name in ('firestore.rules', 'firebase.json', 'firebase.emulator.json',
                     'pubspec.yaml', 'pubspec.lock', 'lib/firebase_options.dart'):
            self.assertEqual(sha(name), old[name])

    def test_all_added_assets_are_unique_and_connected(self):
        seed = runpy.run_path(str(ROOT/'seed_shopease_15.py'))
        entries = seed['products'](ROOT)
        self.assertEqual(len(entries), 15)
        images = {item['imageUrl'] for _, item in entries}
        self.assertEqual(len(images), 15)
        self.assertEqual(len({sha(name) for name in images}), 15)
        resolver = read('lib/models/product_photo.dart')
        for key, item in entries:
            self.assertIn(key, resolver)
            self.assertIn(item['imageUrl'], resolver)
            self.assertTrue((ROOT/item['imageUrl']).read_bytes().startswith(b'\xff\xd8'))
        for name in ('lib/widgets/product_card.dart', 'lib/screens/product_detail_screen.dart',
                     'lib/screens/cart_screen.dart'):
            self.assertIn('productId:', read(name))
        self.assertIn('resolveProductImage(source, productId: productId)', read('lib/widgets/product_image.dart'))

    def test_layout_breakpoints(self):
        code = read('lib/screens/product_catalogue.dart')
        for token in ('width < 300', 'width < 720', 'width < 1050', 'return 4;',
                      'textScale > 1.7', 'GridView.builder', 'SliverGrid(',
                      'mainAxisExtent:', 'product.id'):
            self.assertIn(token, code)
        self.assertIn('maxWidth: 1200', read('lib/screens/home_screen.dart'))

    def test_browser_permission_and_demo_isolation(self):
        platform = read('lib/services/geolocator_device_location.dart')
        self.assertIn('bool get supported => kIsWeb || defaultTargetPlatform == TargetPlatform.android', platform)
        self.assertIn('bool get permissionViaPosition => kIsWeb', platform)
        self.assertIn('if (kIsWeb) return DevicePrecision.unknown;', platform)
        browser = read('lib/services/location_service.dart').split('if (usesBrowserPermission) {', 1)[1].split('if (permission == DevicePermission.denied &&', 1)[0]
        self.assertNotIn('requestPermission()', browser)
        self.assertEqual(browser.count('_readSinglePosition()'), 1)
        self.assertIn('DevicePrecision.unknown', browser)
        self.assertIn('kIsWeb && kDebugMode', read('lib/services/map_provider.dart'))
        self.assertIn("SHOPEASE_MAP_MODE=demo", read('Run_ShopEase_Chrome.cmd'))
        self.assertIn('if (!config.available || config.isDemo) return null;', read('lib/screens/manual_location_picker_screen.dart'))
        for name in ('lib/screens/profile_screen.dart', 'lib/screens/checkout_screen.dart'):
            self.assertIn('result.isClassroom || pin == null || reviewed == null || !reviewed.isComplete', read(name))
            self.assertIn('pickPrivateDeliveryPin(', read(name))
        private = read('lib/screens/private_delivery_pin_screen.dart')
        for token in ('_location.canAcquire', 'await _location.acquire()', '_reviewed',
                      'fix.isFresh(_now)', 'widget.session.isCurrent', 'ManualPinSelection.existingDelivery'):
            self.assertIn(token, private)
        for token in ('FirebaseFirestore', 'MapProviderConfig', 'TileLayer', 'Geocoding(', 'Image.network'):
            self.assertNotIn(token, private)

    def test_strict_repair_formats(self):
        for value, expected in [('Rs 3,499.50', 3499.5), ('PKR 2199', 2199),
                               ('1000 PKR', 1000), ('0.00', 0), (3.25, 3.25)]:
            self.assertEqual(parse_price(value), expected)
        for value in ['USD 20', '3,49', '1.001', '-10', 'free', '1e3',
                      '1000000001', '1,00,000', True, None, float('nan')]:
            self.assertIsNone(parse_price(value))
        self.assertEqual(repair_plan({'title': 'Legacy', 'price': 'Rs 2,400'}),
                         ('repair', {'name':'Legacy', 'price':2400}, []))
        self.assertEqual(repair_plan({'name':'Valid', 'price':2})[0], 'valid')
        for data in [{'title':'A', 'productName':'B', 'price':'20'},
                     {'name':'A','price':'USD 10'},
                     {'name':'A','price':'10','currency':'USD'},
                     {'name':'A','price':'invalid','unitPrice':15},
                     {'name':'A','unitPrice':15,'productPrice':20}]:
            self.assertEqual(repair_plan(data)[0], 'manual')
            self.assertEqual(repair_plan(data)[1], {})

    def test_read_only_and_idempotent_repair(self):
        db = FakeDatabase([
            ('old1', {'title':'A', 'price':'Rs 1,000', 'customField':'preserve'}),
            ('old2', {'name':'B', 'price':'invalid'}),
            ('new', {'name':'C', 'price':2, 'imageUrl':'https://merchant.example/photo.png'}),
        ])
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(audit(db), 2)
            self.assertEqual(db.writes, [])
            self.assertEqual(audit(db, apply=True), 2)
            self.assertEqual(db.writes, [('old1', {'name':'A', 'price':1000})])
            self.assertEqual(audit(db, apply=True), 2)
            self.assertEqual(len(db.writes), 1)
        self.assertEqual(db.snapshots[0].data['customField'], 'preserve')
        self.assertEqual(db.snapshots[1].data['price'], 'invalid')
        self.assertEqual(db.snapshots[2].data['imageUrl'], 'https://merchant.example/photo.png')

if __name__ == '__main__':
    unittest.main()
