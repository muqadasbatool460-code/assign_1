#!/usr/bin/env python3
"""Phase 03 offline contracts and archive provenance; not Flutter execution."""
import json
import unittest
from pathlib import Path
from preserved_files import verify_preserved, digest

ROOT = Path(__file__).resolve().parents[1]


def read(name):
    return (ROOT / name).read_text()


class HomeChecks(unittest.TestCase):
    def test_phase02_file_provenance(self):
        unchanged = json.loads(read('docs/phase02_preserved_sha256.json'))
        changed = json.loads(read('docs/phase03_intentional_changes.json'))
        self.assertEqual(len(unchanged) + len(changed), 90)
        self.assertFalse(set(unchanged) & set(changed))
        verify_preserved(self, unchanged)
        for name, hashes in changed.items():
            self.assertNotEqual(hashes['before'], hashes['after'], name)
            verify_preserved(self, {name: hashes['after']})

    def test_home_owns_catalogue(self):
        host = read('lib/screens/product_list_screen.dart')
        home = read('lib/screens/home_screen.dart')
        self.assertNotIn('ProductCatalogue(', host)
        self.assertNotIn('product_catalogue.dart', host)
        self.assertIn('repository: _repository, onAddToCart: _cart.addProduct', host)
        self.assertEqual(home.count('ProductCatalogue('), 1)
        self.assertIn('repository: repository, onAddToCart: onAddToCart', home)
        self.assertIn('StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>', home)

    def test_catalogue_future_lifecycle(self):
        page = read('lib/screens/product_catalogue.dart')
        for phrase in ('Future<CatalogueResult>.sync(widget.repository.loadProducts)',
                       'didUpdateWidget(covariant ProductCatalogue oldWidget)',
                       'oldWidget.repository != widget.repository',
                       'future: _catalogue', 'if (!mounted) return;',
                       'setState(() { _catalogue = next; })'):
            self.assertIn(phrase, page)
        self.assertEqual(page.count('widget.repository.loadProducts'), 1)

    def test_loading_empty_failure_retry_and_grid(self):
        page = read('lib/screens/product_catalogue.dart')
        for phrase in ('snapshot.connectionState != ConnectionState.done',
                       'snapshot.hasError || !snapshot.hasData', 'CircularProgressIndicator()',
                       'No products yet.', 'Could not load products. Tap to retry.',
                       'onRetry: _retry', 'Refresh products', 'GridView.builder',
                       'catalogueColumnCount', 'ValueKey(product.id)'):
            self.assertIn(phrase, page)

    def test_single_detail_route(self):
        page = read('lib/screens/product_catalogue.dart')
        for phrase in ('_openingDetails || ModalRoute.of(context)?.isCurrent != true',
                       'final repository = widget.repository', 'final addToCart = widget.onAddToCart',
                       'push<void>(MaterialPageRoute<void>', 'productId: productId',
                       '_openProduct(product.id)', 'finally {'):
            self.assertIn(phrase, page)
        self.assertLess(page.index('_openingDetails = true'), page.index('await Navigator'))
        self.assertEqual(page.count('ProductDetailScreen('), 1)

    def test_detail_lifecycle_and_add_guard(self):
        page = read('lib/screens/product_detail_screen.dart')
        for phrase in ('Future<Product?>.sync(', 'oldWidget.productId != widget.productId',
                       'oldWidget.repository != widget.repository', '_generation++',
                       'generation != _generation', 'if (!mounted) return;',
                       '_adding ? null', 'await widget.onAddToCart(product.id)',
                       'ModalRoute.of(context)?.isCurrent != true'):
            self.assertIn(phrase, page)

    def test_retained_navigation_and_user_scope(self):
        host = read('lib/screens/product_list_screen.dart')
        nav = read('lib/screens/main_navigation_host.dart')
        self.assertIn('key: ValueKey(user.uid)', host)
        self.assertIn('CartService(userId: user.uid)', host)
        self.assertIn('OrderService(userId: user.uid)', host)
        self.assertIn('IndexedStack(', nav)
        self.assertIn('child: widget.home', nav)
        self.assertIn('child: widget.profile', nav)

    def test_server_source_and_no_new_dependencies(self):
        repo = read('lib/services/product_service.dart')
        self.assertEqual(repo.count('Source.server'), 2)
        unchanged = json.loads(read('docs/phase02_preserved_sha256.json'))
        for path in ('pubspec.yaml', 'pubspec.lock', 'firebase.json', 'firestore.rules',
                     'lib/services/product_service.dart', 'lib/services/cart_service.dart',
                     'lib/services/order_service.dart'):
            self.assertIn(path, unchanged)

    def test_widget_regression_cases_prepared(self):
        test = read('test/home_integration_test.dart')
        self.assertEqual(test.count("testWidgets('"), 9)
        for phrase in ('completeError', 'syncFailure = true', 'card.onTap()', 'closeTo(before, 1)',
                       'old.pending!.complete', 'old.pendingDetail!.complete', 'repo.detailIds'):
            self.assertIn(phrase, test)

    def test_auth_and_shopping_unchanged(self):
        unchanged = json.loads(read('docs/phase02_preserved_sha256.json'))
        for path in ('lib/main.dart', 'lib/firebase_options.dart', 'lib/screens/login_screen.dart',
                     'lib/screens/sign_up_screen.dart', 'lib/screens/splash_screen.dart',
                     'lib/screens/cart_screen.dart', 'lib/screens/checkout_screen.dart',
                     'lib/screens/main_navigation_host.dart', 'lib/screens/profile_screen.dart'):
            self.assertIn(path, unchanged)


if __name__ == '__main__':
    unittest.main(verbosity=2)
