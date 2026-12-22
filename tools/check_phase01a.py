#!/usr/bin/env python3
"""Offline catalogue and configuration regression checks, not Flutter tests."""
import json
import subprocess
import sys
import unittest
import zipfile
from pathlib import Path
from decimal import Decimal
import yaml
from PIL import Image
from seed_products import load_products
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]

def read(path):
    return (ROOT / path).read_text()

class CatalogueChecks(unittest.TestCase):
    def test_seed_schema_and_prices(self):
        products = load_products()
        self.assertEqual(len(products), 8)
        self.assertEqual(len({p['id'] for p in products}), len(products))
        for p in products:
            self.assertEqual(set(p), {'id','name','price','description','imageUrl'})
            self.assertTrue(p['name'].strip() and p['description'].strip())
            price = Decimal(str(p['price']))
            self.assertTrue(price.is_finite() and price >= 0)
            self.assertEqual(price * 100, (price * 100).to_integral_value())

    def test_registered_images(self):
        self.assertIn('assets/products/', yaml.safe_load(read('pubspec.yaml'))['flutter']['assets'])
        for p in load_products():
            self.assertTrue(p['imageUrl'].startswith('assets/products/'))
            with Image.open(ROOT / p['imageUrl']) as im:
                self.assertEqual(im.format, 'PNG')
                self.assertEqual(im.size, (480, 360))
                im.verify()

    def test_seed_dry_run(self):
        run = subprocess.run([sys.executable, str(ROOT/'tools/seed_products.py')], capture_output=True, text=True, check=True)
        self.assertIn('Dry run: 8 products; no remote access or writes.', run.stdout)
        self.assertEqual(run.stdout.count('products/'), 8)

    def test_seed_rejects_wrong_project(self):
        run = subprocess.run([sys.executable, str(ROOT/'tools/seed_products.py'), '--apply', '--project', 'wrong-project'], capture_output=True, text=True)
        self.assertNotEqual(run.returncode, 0)
        self.assertIn('requires --project shopease-20cd4', run.stderr)
        self.assertNotIn('Created ', run.stdout)

    def test_seed_is_non_overwriting(self):
        script = read('tools/seed_products.py')
        self.assertIn('.create(payload)', script)
        self.assertIn('except AlreadyExists:', script)
        self.assertNotIn('.set(payload)', script)

    def test_catalogue_repository_contract(self):
        service = read('lib/services/product_service.dart')
        self.assertEqual(service.count("collection('products')"), 2)
        self.assertEqual(service.count('Source.server'), 2)
        self.assertIn('Product.fromMap(doc.id', service)
        self.assertIn('skipped++', service)

    def test_catalogue_navigation_and_state_contract(self):
        page = read('lib/screens/product_catalogue.dart')
        for text in ('FutureBuilder<CatalogueResult>', 'CircularProgressIndicator', 'No products yet.',
                     'Could not load products. Tap to retry.', 'GridView.builder', 'catalogueColumnCount',
                     '_openProduct(product.id)', 'productId: productId', 'onRetry: _retry'):
            self.assertIn(text, page)

    def test_detail_and_cart_write_contract(self):
        detail = read('lib/screens/product_detail_screen.dart')
        cart = read('lib/services/cart_service.dart')
        for text in ('loadProduct(widget.productId)', 'if (!mounted) return;', '_adding ? null',
                     'await widget.onAddToCart(product.id)', 'Added to cart', 'Could not add to cart'):
            self.assertIn(text, detail)
        for text in ("collection('users').doc(user.uid)", "collection('cart').doc(productId)",
                     'runTransaction', 'quantity + 1', 'FieldValue.serverTimestamp()', 'SetOptions(merge: true)'):
            self.assertIn(text, cart)

    def test_rule_reference_contract(self):
        rules = read('firestore.rules')
        for text in ('match /products/{productId}', 'allow read: if request.auth != null;',
                     'match /cart/{productId}', 'allow read: if owner(uid);',
                     'allow create, update: if owner(uid)', 'request.resource.data.productId == productId',
                     'request.resource.data.quantity is int', 'request.resource.data.quantity > 0'):
            self.assertIn(text, rules)
        self.assertNotIn('firestore', json.loads(read('firebase.json')))

    def test_image_fallback_contract(self):
        image = read('lib/widgets/product_image.dart')
        self.assertIn('Image.asset(', image)
        self.assertIn('Image.network(', image)
        self.assertEqual(image.count('errorBuilder:'), 2)
        self.assertIn('loadingBuilder:', image)

    def test_no_unintended_baseline_changes(self):
        baseline = ROOT / 'docs/phase00_preserved_sha256.json'
        verify_preserved(self, json.loads(baseline.read_text()))

if __name__ == '__main__':
    unittest.main(verbosity=2)
