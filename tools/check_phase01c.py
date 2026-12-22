#!/usr/bin/env python3
"""Offline source/config checks; no Dart or Firestore execution."""
from preserved_files import verify_preserved
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT/name).read_text()

class CheckoutChecks(unittest.TestCase):
    def test_phase01b_preserved_files(self):
        manifest = json.loads(read('docs/phase01b_preserved_sha256.json'))
        verify_preserved(self, manifest)

    def test_delivery_validators(self):
        model = read('lib/models/order.dart')
        for phrase in ("r'^03\\d{9}$'", 'name.trim()', 'city.trim()', 'address.trim()',
                       'validateName(name)', 'validatePhone(phone)', 'validateCity(city)', 'validateAddress(address)'):
            self.assertIn(phrase, model)

    def test_order_snapshots_and_money(self):
        model = read('lib/models/order.dart')
        for phrase in ('quantity * unitPricePaisa', 'line.lineTotalPaisa', 'List.unmodifiable',
                       'item.product!.pricePaisa', "'unitPricePaisa': unitPricePaisa", "'status': 'placed'",
                       'lines.length > 100', 'item.quantity! > 500', 'toSet().length != lines.length'):
            self.assertIn(phrase, model)

    def test_owner_scope_and_idempotency(self):
        service = read('lib/services/order_service.dart')
        for phrase in ("collection('users').doc(_uid)", "_auth.currentUser?.uid != _uid", "collection('orders').doc().id",
                       "collection('orders').doc(attemptId)", 'if (existing.exists)', 'draft.matchesStored(saved)'):
            self.assertIn(phrase, service)
        self.assertLess(service.index('if (existing.exists)'), service.index('transaction.delete(itemRef)'))

    def test_transaction_read_before_write(self):
        service = read('lib/services/order_service.dart')
        self.assertEqual(service.count('runTransaction<OrderReceipt>'), 1)
        self.assertLess(service.rindex('transaction.get('), service.index('transaction.set(orderRef'))
        self.assertLess(service.index('transaction.set(orderRef'), service.index('transaction.delete(itemRef)'))
        self.assertIn('for (final itemRef in purchased)', service)
        self.assertIn('FieldValue.serverTimestamp()', service)

    def test_stale_cart_and_prices(self):
        service = read('lib/services/order_service.dart')
        for phrase in ("item['quantity'] != line.quantity", "item['productId'] != line.productId",
                       'data == null', 'Product.fromMap(line.productId, data)',
                       'current.pricePaisa != line.unitPricePaisa', 'current.name != line.name', 'throw const CartChangedException()'):
            self.assertIn(phrase, service)

    def test_form_and_retry(self):
        checkout = read('lib/screens/checkout_screen.dart')
        for phrase in ('Form(key: _form', 'SingleChildScrollView', '_form.currentState?.validate()',
                       'DeliveryDetails.validateName', 'DeliveryDetails.validatePhone', 'DeliveryDetails.validateCity',
                       'DeliveryDetails.validateAddress', 'if (_attempt == null)', 'widget.repository.newAttemptId()',
                       'widget.repository.placeOrder(_attemptId!, _attempt!)', 'enabled: _editable', '_active && !_busy && !_picking && !_completed && _attempt == null',
                       'canPop: !_busy && !_picking', 'if (!mounted || !_active || generation != _scopeGeneration) return;', 'Retry order', '_stale = true', 'LinearProgressIndicator()'):
            self.assertIn(phrase, checkout)
        self.assertLess(checkout.index('await widget.repository.placeOrder'), checkout.index('Navigator.of(context).pop(receipt)'))

    def test_success_navigation_and_cart_refresh(self):
        cart = read('lib/screens/cart_screen.dart')
        for phrase in ('push<OrderReceipt>', 'if (receipt != null && mounted && ModalRoute.of(context)?.isCurrent == true && _sessionCurrent)', 'Order placed! ID:',
                       'Navigator.of(context).pop();', 'if (mounted && !completed && _sessionCurrent) _refresh();'):
            self.assertIn(phrase, cart)
        self.assertIn('OrderService(userId: user.uid)', read('lib/screens/product_list_screen.dart'))

    def test_order_reference_rules(self):
        rules = read('firestore.rules')
        order = rules.split('match /orders/{orderId}')[1].split('match /cart/{productId}')[0]
        for phrase in ('allow read: if owner(uid)', 'allow create: if owner(uid)',
                       "request.resource.data.status == 'placed'", 'request.resource.data.createdAt == request.time',
                       'request.resource.data.totalPaisa is int', 'request.resource.data.delivery.phone.matches'):
            self.assertIn(phrase, order)
        self.assertNotIn('allow update', order)
        self.assertNotIn('allow delete', order)
        self.assertNotIn('firestore', json.loads(read('firebase.json')))

    def test_prepared_tests(self):
        self.assertEqual(read('test/order_test.dart').count("test('"), 5)
        self.assertEqual(read('test/checkout_screen_test.dart').count("testWidgets('"), 5)

if __name__ == '__main__':
    unittest.main(verbosity=2)
