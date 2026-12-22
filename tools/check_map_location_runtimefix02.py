"""Consolidated repair source checks and offline seeder tests."""
import contextlib
import hashlib
import io
import json
from pathlib import Path
import runpy
import unittest

from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]
def read(name):
    return (ROOT / name).read_text(encoding='utf-8')
def sha(name):
    return hashlib.sha256((ROOT / name).read_bytes()).hexdigest()

class AlreadyExists(Exception):
    pass

class Document:
    def __init__(self, data, key):
        self.data, self.key = data, key
    def create(self, value):
        if self.key in self.data:
            raise AlreadyExists()
        self.data[self.key] = dict(value)
    def get(self):
        return self
    def to_dict(self):
        return dict(self.data[self.key])

class Database:
    def __init__(self):
        self.data = {}
    def collection(self, name):
        if name != 'products':
            raise AssertionError(name)
        return self
    def document(self, key):
        return Document(self.data, key)

class RuntimeFix02Checks(unittest.TestCase):
    def test_exact_predecessor_and_scope(self):
        old = json.loads(read('docs/map_location/runtimefix02_input_sha256.json'))
        changes = json.loads(read('docs/phase19_runtimefix02_intentional_changes.json'))
        self.assertEqual(len(old), 278)
        self.assertEqual(set(changes), {
            'lib/widgets/order_destination_section.dart',
            'lib/screens/product_catalogue.dart',
            'test/profile_screen_test.dart',
            'test/product_catalogue_test.dart',
            'tools/check_map_location_runtimefix01.py',
        })
        for name, pair in changes.items():
            self.assertEqual(pair['before'], old[name])
        verify_preserved(self, {name: pair['after'] for name, pair in changes.items()})
        verify_preserved(self, old)
        self.assertEqual(len(list((ROOT/'test').rglob('*_test.dart'))), 38)
        self.assertFalse((ROOT/'test/widget_test.dart').exists())

    def test_chrome_scaffold_and_launcher(self):
        index = read('web/index.html')
        self.assertIn('<base href="$FLUTTER_BASE_HREF">', index)
        self.assertIn('src="flutter_bootstrap.js" async', index)
        self.assertIn('<title>ShopEase</title>', index)
        manifest = json.loads(read('web/manifest.json'))
        self.assertEqual(manifest['name'], 'ShopEase')
        for icon in manifest['icons']:
            self.assertTrue((ROOT/'web'/icon['src']).is_file())
        self.assertEqual(sha('web/icons/Icon-192.png'), sha('android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png'))
        script = read('Run_ShopEase_Chrome.cmd')
        for fragment in ('run -d chrome --web-port=8085', 'run -d chrome --profile',
                         'pub get', 'Counter increments smoke test',
                         'pumpWidget(const MyApp())', 'find.byIcon(Icons.add)',
                         'widget_test.dart.counter-template.bak'):
            self.assertIn(fragment, script)
        self.assertNotIn('flutter create', script)
        self.assertNotIn('seed_shopease_15.py', script)
        self.assertNotIn('pub upgrade', script)
        self.assertNotIn('firebase deploy', script)

    def test_remaining_lint_and_profile_tap(self):
        destination = read('lib/widgets/order_destination_section.dart')
        self.assertIn('ModalRoute.of(context)?.isCurrent != true) {\n        return;', destination)
        profile = read('test/profile_screen_test.dart')
        helper = profile.split('Future<void> save(', 1)[1].split('Finder tab', 1)[0]
        self.assertEqual(helper.count('await tester.pumpAndSettle();'), 2)
        self.assertIn('Scrollable.ensureVisible(tester.element(button), alignment: 0.5)', helper)
        self.assertIn('expect(button.hitTestable(), findsOneWidget)', helper)
        self.assertIn('await tester.tap(button)', helper)

    def test_catalogue_error_and_recovery_contract(self):
        catalogue = read('lib/screens/product_catalogue.dart')
        self.assertIn("error.message == 'No valid products in the catalogue.'", catalogue)
        self.assertIn('Could not load products. Tap to retry.', catalogue)
        self.assertIn('No valid products found. Check the catalogue data and retry.', catalogue)
        self.assertIn('invalid catalogue data has a distinct recoverable message',
                      read('test/product_catalogue_test.dart'))

    def test_seed_data_and_repeat_safety(self):
        seed = runpy.run_path(str(ROOT/'seed_shopease_15.py'))
        products = seed['products'](ROOT)
        self.assertEqual(len(products), 15)
        self.assertEqual(len(set(k for k, _ in products)), 15)
        for key, product in products:
            self.assertTrue(key.startswith('shopease-demo-'))
            self.assertTrue(seed['valid_payload'](product))
            self.assertTrue((ROOT/product['imageUrl']).is_file())
            self.assertIsInstance(product['price'], int)
        db = Database()
        db.data['unrelated'] = {'name': 'Preserve this', 'price': 'bad'}
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(seed['seed'](db, products, AlreadyExists), 0)
            first = {k: dict(v) for k, v in db.data.items()}
            self.assertEqual(seed['seed'](db, products, AlreadyExists), 0)
            self.assertEqual(db.data, first)
            first_id = products[0][0]
            db.data[first_id]['price'] = 'bad'
            self.assertEqual(seed['seed'](db, products, AlreadyExists), 2)
            self.assertEqual(db.data[first_id]['price'], 'bad')
            self.assertEqual(db.data['unrelated'], first['unrelated'])

if __name__ == '__main__':
    unittest.main()
