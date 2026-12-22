#!/usr/bin/env python3
"""Offline source/contract checks; not an execution of Dart or Firebase."""
from preserved_files import verify_preserved
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text()

class CartChecks(unittest.TestCase):
    def test_phase01a_preserved_files(self):
        hashes = json.loads(read('docs/phase01a_preserved_sha256.json'))
        self.assertEqual(len(hashes), 60)
        verify_preserved(self, hashes)

    def test_owner_scope(self):
        s = read('lib/services/cart_service.dart')
        self.assertEqual(s.count("collection('users').doc(user.uid)"), 4)
        self.assertIn('_expectedUid != null && user.uid != _expectedUid', s)
        self.assertGreaterEqual(s.count('_checkSession(user.uid)'), 5)
        self.assertIn('CartService(userId: user.uid)', read('lib/screens/product_list_screen.dart'))

    def test_server_cart_reads_and_authoritative_prices(self):
        s = read('lib/services/cart_service.dart')
        self.assertIn(".collection('cart').get(const GetOptions(source: Source.server))", s)
        self.assertIn("collection('products').doc(doc.id)", s)
        self.assertEqual(s.count('Source.server'), 2)
        self.assertIn('Product.fromMap(doc.id, productData)', s)
        self.assertIn("data['productId'] == doc.id", s)
        self.assertNotIn("data['price']", s)

    def test_increment_and_decrement_transactions(self):
        s = read('lib/services/cart_service.dart')
        self.assertEqual(s.count('runTransaction'), 3)
        for phrase in ('quantity + 1', 'quantity + delta', 'delta != 1 && delta != -1', 'next < 1',
                       'transaction.get(item)', 'transaction.get(product)', 'FieldValue.serverTimestamp()', 'SetOptions(merge: true)'):
            self.assertIn(phrase, s)
        self.assertEqual(s.count('transaction.set(item'), 2)

    def test_delete_and_rules(self):
        s = read('lib/services/cart_service.dart')
        self.assertIn('if (snapshot.exists) transaction.delete(item);', s)
        rules = read('firestore.rules')
        self.assertIn('allow delete: if owner(uid);', rules)
        self.assertIn('request.auth != null && request.auth.uid == uid', rules)
        self.assertNotIn('firestore', json.loads(read('firebase.json')))

    def test_integer_money_and_checkout_guard(self):
        s = read('lib/models/cart_item.dart')
        for phrase in ('value is int && value > 0', 'product!.pricePaisa * quantity!',
                       'int get subtotalPaisa', 'items.every((item) => item.isAvailable)', 'List.unmodifiable(items)'):
            self.assertIn(phrase, s)

    def test_cart_entry_and_mutation_controls(self):
        landing = read('lib/screens/product_list_screen.dart')
        self.assertIn("tooltip: 'Open cart'", landing)
        self.assertIn('CartScreen(repository: cart, profileRepository: profileRepository,', landing)
        s = read('lib/screens/cart_screen.dart')
        for phrase in ('changeQuantity(item.productId, -1)', 'changeQuantity(item.productId, 1)',
                       'removeProduct(item.productId)', '_busy || !item.isAvailable',
                       'item.quantity! <= 1', 'if (!mounted || !_sessionCurrent) return;', 'if (_busy || !_sessionCurrent) return;', 'formatPkr(cart.subtotalPaisa)'):
            self.assertIn(phrase, s)

    def test_loading_empty_error_refresh(self):
        s = read('lib/screens/cart_screen.dart')
        for phrase in ('FutureBuilder<CartContents>', 'CircularProgressIndicator', 'Your cart is empty',
                       'Could not load cart. Tap to retry.', 'Could not update cart. Please try again.',
                       'onRetry: _refresh', 'widget.repository.loadCart()', 'Refresh cart'):
            self.assertIn(phrase, s)

    def test_unavailable_rows_and_checkout_route(self):
        s = read('lib/screens/cart_screen.dart')
        self.assertIn('Unavailable or invalid item. Remove it before checkout.', s)
        self.assertIn('_busy || !cart.canCheckout', s)
        self.assertIn('CheckoutScreen(cart: cart, repository: orderRepository,', s)
        self.assertIn('if (mounted && !completed && _sessionCurrent) _refresh();', s)
        checkout = read('lib/screens/checkout_screen.dart')
        self.assertIn('Delivery information', checkout)
        self.assertIn('widget.repository.placeOrder(', checkout)
        self.assertNotIn('FirebaseFirestore', checkout)

    def test_prepared_flutter_tests(self):
        self.assertEqual(read('test/cart_item_test.dart').count("test('"), 4)
        self.assertEqual(read('test/cart_screen_test.dart').count("testWidgets('"), 9)

if __name__ == '__main__':
    unittest.main(verbosity=2)
