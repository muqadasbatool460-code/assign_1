#!/usr/bin/env python3
"""Offline source and provenance checks, not Dart or Firebase execution."""
import json
import unittest
from pathlib import Path
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]
def read(name): return (ROOT / name).read_text()

class BonusChecks(unittest.TestCase):
    def test_phase06_provenance(self):
        unchanged = json.loads(read('docs/phase06_preserved_sha256.json'))
        changed = json.loads(read('docs/phase07_intentional_changes.json'))
        self.assertEqual(len(unchanged) + len(changed), 128)
        self.assertFalse(set(unchanged) & set(changed))
        verify_preserved(self, unchanged)
        for name, hashes in changed.items():
            self.assertNotEqual(hashes['before'], hashes['after'])
            verify_preserved(self, {name: hashes['after']})
        for name in ('firebase.json', 'firestore.rules', 'lib/firebase_options.dart', 'pubspec.yaml', 'pubspec.lock', 'lib/services/order_service.dart', 'lib/services/profile_service.dart', 'lib/services/android_order_notifications.dart'):
            self.assertIn(name, unchanged)

    def test_checkout_repository_wiring(self):
        self.assertIn('profileRepository: profileRepository', read('lib/screens/product_list_screen.dart'))
        self.assertIn('profileRepository: profileRepository', read('lib/screens/cart_screen.dart'))
        screen = read('lib/screens/checkout_screen.dart')
        self.assertIn('await repository.loadProfile()', screen)
        for name in ('name', 'phone', 'city', 'address'):
            self.assertIn(f"fill('checkout-{name}', _{name}, profile.{name})", screen)
        self.assertNotIn('saveProfile(', screen)

    def test_autofill_draft_safety(self):
        screen = read('lib/screens/checkout_screen.dart')
        for phrase in ('_editedFields.add(key)', '!_editedFields.contains(key)', 'controller.text.isEmpty', 'if (_attempt == null && !_busy)', 'generation != _profileGeneration', 'if (!mounted', 'Retry profile', 'Enter delivery details manually'):
            self.assertIn(phrase, screen)
        self.assertIn('widget.repository.placeOrder(_attemptId!, _attempt!)', screen)

    def test_three_tabs_and_state_retention(self):
        screen = read('lib/screens/main_navigation_host.dart')
        self.assertEqual(screen.count('NavigationDestination('), 3)
        self.assertIn('index < 3', screen)
        self.assertIn('TickerMode(enabled: _selectedIndex == 2, child: widget.orders)', screen)
        self.assertLess(screen.index("label: 'Home'"), screen.index("label: 'Profile'"))
        self.assertLess(screen.index("label: 'Profile'"), screen.index("label: 'Orders'"))
        self.assertIn('orders: OrdersScreen(repository: _historyRepository,', read('lib/screens/product_list_screen.dart'))

    def test_uid_bound_history_read(self):
        source = read('lib/services/order_history_service.dart')
        for phrase in ('_auth.currentUser?.uid != _uid', "collection('users').doc(_uid)", "collection('orders').snapshots(includeMetadataChanges: true)", '_checkSession();', 'doc.metadata.hasPendingWrites', 'snapshot.metadata.isFromCache'):
            self.assertIn(phrase, source)
        self.assertGreaterEqual(source.count('_checkSession();'), 2)
        self.assertNotIn('collectionGroup', source)
        self.assertIn('allow read: if owner(uid)', read('firestore.rules'))

    def test_snapshot_parser_and_sort(self):
        model = read('lib/models/order_history.dart')
        for phrase in ('List.unmodifiable', 'line.lineTotalPaisa', 'data[\'totalPaisa\'] != total', "data['itemCount'] != count", 'b.createdAt.compareTo(a.createdAt)', '!ids.add(productId)', 'delivery.isValid'):
            self.assertIn(phrase, model)
        self.assertIn('on FormatException', read('lib/services/order_history_service.dart'))

    def test_history_states_and_retry(self):
        screen = read('lib/screens/orders_screen.dart')
        for phrase in ('StreamBuilder<OrderHistory>', 'ConnectionState.waiting', 'snapshot.hasError', 'Retry orders', 'Refresh orders', 'No orders yet.', 'No cached orders.', 'history.invalidCount', 'history.fromCache', 'oldWidget.repository != widget.repository'):
            self.assertIn(phrase, screen)

    def test_order_details_snapshot_and_navigation(self):
        screen = read('lib/screens/orders_screen.dart')
        self.assertIn('_opening || !isActive() || ModalRoute.of(context)?.isCurrent != true', screen)
        self.assertIn('OrderDetailScreen(order: order,', screen)
        detail = read('lib/screens/order_detail_screen.dart')
        for phrase in ('order.id', 'order.createdAt', 'order.status', 'order.items', 'item.unitPricePaisa', 'item.lineTotalPaisa', 'order.totalPaisa', 'order.delivery.name', 'order.delivery.phone', 'order.delivery.city', 'order.delivery.address'):
            self.assertIn(phrase, detail)
        self.assertNotIn('Firestore', detail)

    def test_inherited_checkout_and_notifications_retained(self):
        host = read('lib/screens/product_list_screen.dart')
        self.assertIn('final orderRepository = NotifyingOrderRepository(', host)
        self.assertIn('if (mounted && _uid == user.uid && !_redirecting &&', host)
        self.assertRegex(host, r'FirebaseAuth\.instance\.currentUser\?\.uid == user\.uid\) \{\s+_tab\.value = 0;')
        self.assertIn('key: ValueKey(user.uid)', host)
        self.assertIn('FirebaseAuth.instance.signOut()', host)
        self.assertIn('onLogout: _logout', host)

    def test_prepared_cases(self):
        self.assertEqual(read('test/order_history_test.dart').count("test('"), 5)
        self.assertEqual(read('test/orders_screen_test.dart').count("testWidgets('"), 5)
        self.assertEqual(read('test/checkout_autofill_test.dart').count("testWidgets('"), 5)

if __name__ == '__main__': unittest.main(verbosity=2)
