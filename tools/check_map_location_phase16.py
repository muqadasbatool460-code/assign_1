"""Phase 16 offline source and contract tests; not Dart or emulator execution."""
import hashlib
import json
from copy import deepcopy
from pathlib import Path
import unittest
from preserved_files import verify_preserved
from check_map_location_phase10 import order_pin_write_allowed, pin, bound_pin, deep_equal

ROOT=Path(__file__).resolve().parents[1]
def read(name): return (ROOT/name).read_text(encoding='utf-8')
def sha(name): return hashlib.sha256((ROOT/name).read_bytes()).hexdigest()

class Phase16Checks(unittest.TestCase):
    def test_input_provenance_chain(self):
        old=json.loads(read('docs/map_location/phase16_input_sha256.json'))
        changes=json.loads(read('docs/phase16_intentional_changes.json'))
        self.assertEqual(len(old),235)
        self.assertEqual(set(changes),{
            'firestore.rules','lib/models/order.dart','lib/screens/cart_screen.dart',
            'lib/screens/checkout_screen.dart','lib/screens/product_list_screen.dart',
            'tools/rules_tests/rules.test.mjs','tools/check_map_location_phase12.py',
            'tools/check_map_location_phase13.py','tools/check_map_location_phase14.py',
            'tools/check_map_location_phase15.py','tools/check_phase01b.py',
            'tools/check_phase01c.py','tools/check_phase02.py',
            'tools/check_phase09.py'})
        for name, change in changes.items():
            self.assertEqual(old[name],change['before'])
            self.assertNotEqual(change['before'],change['after'])
        verify_preserved(self,old)

    def test_profile_location_map_and_checkout_transaction_unchanged(self):
        old=json.loads(read('docs/map_location/phase16_input_sha256.json'))
        for name in ('lib/models/user_profile.dart','lib/models/profile_location_binding.dart',
            'lib/models/delivery_location.dart','lib/services/profile_service.dart',
            'lib/screens/profile_screen.dart','lib/screens/manual_location_picker_screen.dart',
            'lib/services/manual_pin_selection.dart','lib/services/location_service.dart',
            'lib/widgets/delivery_map.dart','lib/widgets/map_surface.dart',
            'lib/services/order_service.dart','lib/services/notifying_order_repository.dart',
            'lib/services/order_notifications.dart','lib/services/cart_service.dart',
            'lib/models/order_history.dart','lib/screens/order_detail_screen.dart',
            'lib/screens/orders_screen.dart','lib/services/order_history_service.dart',
            'lib/theme/app_theme.dart','lib/main.dart','pubspec.yaml','pubspec.lock',
            'firebase.json','firebase.emulator.json','lib/firebase_options.dart',
            'android/app/src/main/AndroidManifest.xml'):
            if name in ('pubspec.yaml','lib/screens/orders_screen.dart','lib/screens/order_detail_screen.dart',
                         'lib/models/order_history.dart','lib/widgets/delivery_map.dart',
                        'lib/services/cart_service.dart','lib/widgets/map_surface.dart',
                        'lib/services/location_service.dart','lib/main.dart',
                        'android/app/src/main/AndroidManifest.xml',
                        'lib/screens/manual_location_picker_screen.dart','lib/widgets/settings_section.dart',
                        'lib/screens/profile_screen.dart'):
                verify_preserved(self, {name: old[name]})
            else:
                verify_preserved(self, {name: old[name]})

    def test_optional_core_delivery_snapshot(self):
        model=read('lib/models/order.dart')
        for token in ("import 'delivery_location.dart'",'final DeliveryLocation? deliveryLocation',
            "if (deliveryLocation != null) 'deliveryLocation': deliveryLocation!.toMap()",
            'if (!delivery.isValid)', 'List.unmodifiable(cart.items.map(OrderLine.fromCartItem))'):
            self.assertIn(token,model)
        self.assertNotIn('addressBinding',model)

    def test_recursive_receipt_exact_match_and_number_validation(self):
        model=read('lib/models/order.dart')
        for token in ("Map<String, dynamic>.of(data)..remove('createdAt')",
            'return _sameValue(toMap(), payload)', 'actual.length == expected.length',
            'actual.containsKey(entry.key)', '_sameValue(entry.value, actual[entry.key])',
            'actual is! List || expected.length != actual.length', '_sameValue(expected[i], actual[i])',
            'actual is num && expected.isFinite && actual.isFinite',
            'actual is int && expected == actual','actual is String && expected == actual'):
            self.assertIn(token,model)
        self.assertNotIn('sameMap(',model)

    def test_autofill_respects_dirty_group_and_saved_binding(self):
        ui=read('lib/screens/checkout_screen.dart')
        for token in ('await repository.loadProfile()', '!_editedFields.contains(key) && controller.text.isEmpty',
            'if (!_pinTouched && !_picking', "!_editedFields.contains('checkout-city')",
            "!_editedFields.contains('checkout-address')", '_city.text == profile.city && _address.text == profile.address',
            '!profile.hasUnusableDeliveryLocation','address?.isComplete == true',
            '_pin = profile.deliveryLocation','_pinAddress = address','_pinFromProfile = true'):
            self.assertIn(token,ui)
        self.assertIn('generation != _profileGeneration || !_active',ui)
        self.assertNotIn('saveProfile(',ui)

    def test_picker_cancel_and_text_only_race_guards(self):
        ui=read('lib/screens/checkout_screen.dart')
        for token in ('_pinTouched = true',"_editedFields.addAll(['checkout-city', 'checkout-address'])",
            'if (result == null) return','result.isClassroom || pin == null || reviewed == null || !reviewed.isComplete',
            'requireReviewedAddress: true','_config.available && !_config.isDemo','widget.locationSession != null',
            '_city.text = reviewed.city','_address.text = reviewed.street','_pinAddress = reviewed',
            'void _useTextOnly()',"'checkout-text-only'",'void _fieldChanged(String key)',
            "key == 'checkout-city' || key == 'checkout-address'",'_dropPin()',
            '_pinAddress?.city == _city.text.trim()', '_pinAddress?.street == _address.text.trim()'):
            self.assertIn(token,ui)
        self.assertNotIn('cloud_firestore',ui)
        self.assertNotIn('SharedPreferences',ui)

    def test_immutable_attempt_frozen_before_submission_and_retry(self):
        ui=read('lib/screens/checkout_screen.dart')
        for token in ('deliveryLocation: _boundPin','_attemptId = widget.repository.newAttemptId()',
            '_attempt = draft','_profileGeneration++','widget.repository.placeOrder(_attemptId!, _attempt!)',
            '!_picking && !_completed && _attempt == null', 'checkout-location-locked',
            '_attempt!.delivery.deliveryLocation','canPop: !_busy && !_picking',
            '_busy || _picking || _completed || _stale'):
            self.assertIn(token,ui)
        self.assertEqual(ui.count('widget.repository.newAttemptId()'),1)
        self.assertLess(ui.index('final draft = OrderDraft'),ui.index('widget.repository.newAttemptId()'))
        self.assertLess(ui.index('_attempt = draft'),ui.index('await widget.repository.placeOrder'))
        self.assertIn('if (_attempt == null)',ui)

    def test_session_scope_reaches_cart_and_checkout(self):
        host=read('lib/screens/product_list_screen.dart')
        cart=read('lib/screens/cart_screen.dart')
        ui=read('lib/screens/checkout_screen.dart')
        self.assertIn('locationSession: locationSession, orderRepository:',host)
        self.assertIn('locationSession: session',cart)
        self.assertIn('&& _sessionCurrent)',cart)
        for token in ('session?.changes.listen','_scopeGeneration++','!identical(oldWidget.locationSession, widget.locationSession)',
            '!identical(oldWidget.repository, widget.repository)', '!identical(oldWidget.cart, widget.cart)',
            'generation != _scopeGeneration || !_active','_name.clear()','_address.clear()','_attempt = null',
            'Your session has ended. Sign in again.'):
            self.assertIn(token,ui)

    def test_order_rules_optional_strict_core_owner_and_immutability(self):
        rules=read('firestore.rules')
        order=rules.split('match /orders/{orderId}',1)[1].split('match /cart/{productId}',1)[0]
        for token in ("!('deliveryLocation' in delivery)",'validLocationCore(delivery.deliveryLocation)',
            "!('addressBinding' in delivery.deliveryLocation)",
            "delivery.keys().hasAll(['name', 'phone', 'city', 'address'])",
            "delivery.keys().hasOnly(['name', 'phone', 'city', 'address', 'deliveryLocation'])",
            'validOrderLocation(request.resource.data.delivery)', 'allow read: if owner(uid)',
            'allow create: if owner(uid)', 'request.resource.data.totalPaisa is int',
            'request.resource.data.createdAt == request.time'):
            self.assertIn(token,order)
        for token in ('allow update','allow delete','allow write'):
            self.assertNotIn(token,order)
        self.assertNotIn('firestore',json.loads(read('firebase.json')))

    def test_reference_pin_equality_and_legacy_rules(self):
        self.assertTrue(order_pin_write_allowed({}))
        self.assertTrue(order_pin_write_allowed({'deliveryLocation':pin()}))
        self.assertFalse(order_pin_write_allowed({'deliveryLocation':bound_pin()}))
        for invalid in (None,True,{'latitude':30}, pin(accuracyMeters=2), pin(latitude=float('nan'))):
            self.assertFalse(order_pin_write_allowed({'deliveryLocation':invalid}))
        original={'delivery':{'city':'Demo City','address':'Street','deliveryLocation':pin()}}
        copy=deepcopy(original)
        self.assertTrue(deep_equal(original,copy))
        copy['delivery']['deliveryLocation']['latitude'] += 0.00000001
        self.assertFalse(deep_equal(original,copy))

    def test_test_sources_and_isolated_emulator(self):
        self.assertEqual(read('test/order_location_snapshot_test.dart').count("test('"),9)
        self.assertEqual(read('test/checkout_location_test.dart').count("testWidgets('"),18)
        js=read('tools/rules_tests/rules.test.mjs')
        self.assertEqual(js.count("\ntest('"),19)
        for token in ('demo-shopease-a3','127.0.0.1:8080','invalid order pin rejects the entire batch',
            'snapshot and cart clearing commit together','same ID cannot be overwritten',
            'batch.delete(cartRef)','await assertFails(batch.commit())'):
            self.assertIn(token,js)
        self.assertNotIn('shopease-20cd4',js)

if __name__=='__main__': unittest.main(verbosity=2)
