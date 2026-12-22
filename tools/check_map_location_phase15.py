"""Phase 15 source/provenance and schema reference checks (not emulator/Dart execution)."""
import hashlib
import json
from copy import deepcopy
from pathlib import Path
import unittest

from preserved_files import verify_preserved
from check_map_location_phase10 import (profile, bound_pin, profile_pin_transition_allowed,
    profile_pin_usable, pin, deep_equal)

ROOT = Path(__file__).resolve().parents[1]
def read(name): return (ROOT/name).read_text(encoding='utf-8')
def sha(name): return hashlib.sha256((ROOT/name).read_bytes()).hexdigest()

class Phase15SourceChecks(unittest.TestCase):
    def test_previous_zip_and_intentional_change_chain(self):
        old=json.loads(read('docs/map_location/phase15_input_sha256.json'))
        changes=json.loads(read('docs/phase15_intentional_changes.json'))
        self.assertEqual(len(old),226)
        self.assertEqual(set(changes),{
            'firestore.rules','lib/models/user_profile.dart',
            'lib/screens/manual_location_picker_screen.dart',
            'lib/screens/product_list_screen.dart','lib/screens/profile_screen.dart',
            'lib/services/profile_service.dart','tools/check_map_location_phase10.py',
            'tools/check_map_location_phase12.py','tools/check_map_location_phase13.py',
            'tools/check_map_location_phase14.py','tools/check_phase04.py','tools/check_phase08.py',
            'tools/check_phase09.py','tools/rules_tests/rules.test.mjs'})
        for name, change in changes.items():
            self.assertEqual(old[name],change['before'])
            self.assertNotEqual(change['before'],change['after'])
        verify_preserved(self,old)

    def test_checkout_orders_native_dependencies_and_brand_byte_identical(self):
        old=json.loads(read('docs/map_location/phase15_input_sha256.json'))
        # Phase 16 changes only the checkout/cart wiring and order payload model.
        verify_preserved(self, {name: old[name] for name in
            ('lib/screens/checkout_screen.dart','lib/screens/cart_screen.dart','lib/models/order.dart')})
        for name in ('lib/screens/orders_screen.dart','lib/screens/order_detail_screen.dart',
            'lib/models/order_history.dart','lib/services/order_service.dart',
            'lib/services/order_history_service.dart','lib/services/cart_service.dart',
            'lib/services/order_notifications.dart','lib/services/android_order_notifications.dart',
            'lib/screens/main_navigation_host.dart','lib/theme/app_theme.dart','lib/main.dart',
            'lib/services/location_service.dart','lib/services/geolocator_device_location.dart',
            'lib/services/native_address_geocoder.dart','lib/widgets/map_surface.dart',
            'lib/widgets/delivery_map.dart','lib/models/delivery_location.dart',
            'lib/services/manual_pin_selection.dart','lib/widgets/settings_section.dart',
            'pubspec.yaml','pubspec.lock','android/app/src/main/AndroidManifest.xml',
            'firebase.json','firebase.emulator.json','lib/firebase_options.dart'):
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

    def test_model_old_profile_fallback_and_profile_only_binding(self):
        model=read('lib/models/user_profile.dart')
        binding=read('lib/models/profile_location_binding.dart')
        for token in ('DeliveryLocation? deliveryLocation','hasUnusableDeliveryLocation',
            'ProfileLocationBinding.read(data)',"data.containsKey('deliveryLocation') && location == null",
            'if (deliveryLocation != null)', 'ProfileLocationBinding.write(deliveryLocation!, city, address)',
            'ProfileLocationBinding.validAddress(city, address)'):
            self.assertIn(token,model)
        for token in ("profile['city']", "profile['address']", "raw['addressBinding']",
            'raw is! Map<String, dynamic>', 'city is! String', 'address is! String',
            'city == city.trim()', 'address == address.trim()', 'city.length <= 120',
            'address.length <= 500','bound.length != 2',"bound['city'] != city",
            "bound['address'] != address", "Map<String, dynamic>.of(raw)..remove('addressBinding')",
            'DeliveryLocation.tryFromMap(core)', "...pin.toMap()",
            "'addressBinding': {'city': city, 'address': address}"):
            self.assertIn(token,binding)
        self.assertNotIn('addressBinding',read('lib/models/delivery_location.dart'))
        self.assertNotIn('addressBinding',read('lib/models/order.dart'))

    def test_transaction_exact_replace_delete_create_and_metadata(self):
        svc=read('lib/services/profile_service.dart')
        for token in ("_firestore.collection('users').doc(_uid)",'user.uid != _uid',
            'GetOptions(source: Source.server)','if (!profile.isValid)',
            'transaction.get(_user)','final user = _checkSession()',
            "data['email'] = user.email", "data['createdAt'] = FieldValue.serverTimestamp()",
            'transaction.set(_user, data)', 'transaction.update(_user, data)',
            "existing.data()?.containsKey('deliveryLocation') == true",
            "data['deliveryLocation'] = FieldValue.delete()"):
            self.assertIn(token,svc)
        self.assertNotIn('SetOptions(merge: true)',svc)
        self.assertLess(svc.index('if (!existing.exists)'),svc.index("data['email']"))
        self.assertLess(svc.index('transaction.get(_user)'),svc.index('final user = _checkSession()'))
        self.assertGreaterEqual(svc.count('_checkSession();'),6)

    def test_picker_is_explicit_complete_and_demo_isolation(self):
        ui=read('lib/screens/profile_screen.dart')
        picker=read('lib/screens/manual_location_picker_screen.dart')
        for token in ('widget.locationSession != null','_config.available && !_config.isDemo',
            'pickDeliverySelection(context, config: config, initial: initial',
            'initialAddress: address, session: session','requireReviewedAddress: true',
            'if (result == null) return','result.isClassroom || pin == null || reviewed == null || !reviewed.isComplete',
            '_city.text = reviewed.city','_address.text = reviewed.street','_pin = pin'):
            self.assertIn(token,ui)
        for token in ('this.requireReviewedAddress = false','if (requireReviewedAddress && session == null) return null',
            '(_draft.address?.isComplete == true && !_draft.addressNeedsReview)',
            'if (!_active || _reviewing || !_reviewComplete) return',
            '_draft.canConfirm && _active && !_reviewing && _reviewComplete',
            'requireReviewedAddress && result?.address?.isComplete != true'):
            self.assertIn(token,picker)
        self.assertEqual(ui.count('await widget.repository.saveProfile(profile)'),1)
        self.assertNotIn('saveProfile(',ui.split('Future<void> _openLocation(',1)[1])

    def test_draft_direct_edits_and_remove_never_write_immediately(self):
        ui=read('lib/screens/profile_screen.dart')
        remove=ui.split('void _removePin()',1)[1].split('void _onFieldChanged',1)[0]
        edit=ui.split('void _onFieldChanged',1)[1].split('void dispose()',1)[0]
        for token in ('_pin = null','_pinChanged = true','_message = null'):
            self.assertIn(token,remove)
            self.assertIn(token,edit)
        self.assertIn("id == 'profile-city' || id == 'profile-address'",edit)
        self.assertNotIn('repository',remove)
        self.assertNotIn('repository',edit)
        self.assertIn('deliveryLocation: _pin',ui)
        self.assertIn('LocationPinPreview(coordinate: pin?.coordinate',ui)
        self.assertIn('profile-stale-pin',ui)
        self.assertIn('profile-map-unavailable',ui)
        self.assertIn('profile-remove-location',ui)
        self.assertIn('onPressed: _editable ? _save : null',ui)

    def test_session_guards_and_original_host_isolation(self):
        ui=read('lib/screens/profile_screen.dart')
        host=read('lib/screens/product_list_screen.dart')
        for token in ('_sessionChanges = session?.changes.listen','_generation++',
            '_fill(UserProfile.fromMap(const {}))','!identical(session, widget.locationSession)',
            '!mounted || generation != _generation || !_active','_unbindSession()',
            'if (!_active) return const Center','!_saving && !_picking'):
            self.assertIn(token,ui)
        self.assertIn('_profileLocationSession = FirebaseLocationSession.capture()',host)
        self.assertIn('locationSession: _profileLocationSession',host)
        self.assertIn('key: ValueKey(user.uid)',host)
        self.assertIn('pushAndRemoveUntil',host)
        self.assertNotIn('cloud_firestore',ui)
        self.assertNotIn('SharedPreferences',ui)

    def test_rules_strict_shape_numeric_bounds_and_legacy_compatibility(self):
        rules=read('firestore.rules')
        new_profile=rules.split('match /users/{uid}',1)[1].split('match /orders/{orderId}',1)[0]
        for token in ('pin is map',"pin.keys().hasAll(['latitude', 'longitude', 'source'])",
            "pin.keys().hasOnly(['latitude', 'longitude', 'source', 'accuracyMeters', 'addressBinding'])",
            'pin.latitude is number && pin.latitude >= -90 && pin.latitude <= 90',
            'pin.longitude is number && pin.longitude >= -180 && pin.longitude <= 180',
            "pin.source in ['manualPin', 'device']", "pin.source == 'device' && pin.accuracyMeters is number",
            'pin.accuracyMeters > 0 && pin.accuracyMeters <= 20100000',
            "binding.keys().hasOnly(['city', 'address'])",
            'binding.city == binding.city.trim() && binding.address == binding.address.trim()',
            "binding.city == data.get('city', '')", "binding.address == data.get('address', '')",
            "!('deliveryLocation' in data)","'addressBinding' in data.deliveryLocation",
            'validProfileLocation(request.resource.data)',"affectedKeys().hasAny(['deliveryLocation'])",
            'allow read: if owner(uid)', 'allow create: if owner(uid)','allow update: if owner(uid)',
            "affectedKeys().hasOnly(['name', 'phone', 'city', 'address', 'deliveryLocation'])"):
            self.assertIn(token,new_profile)
        self.assertNotIn('allow delete',new_profile)
        self.assertNotIn('allow write',new_profile)
        self.assertIn('validOrderLocation(request.resource.data.delivery)',rules.split('match /orders/{orderId}',1)[1])
        self.assertNotIn('deliveryLocation',rules.split('match /cart/{productId}',1)[1])
        self.assertNotIn('firestore',json.loads(read('firebase.json')))

    def test_old_client_transition_reference_and_new_client_cleanup(self):
        stored=profile(deliveryLocation=bound_pin())
        stale=deepcopy(stored)
        stale['address']='Edited by older app'
        self.assertTrue(profile_pin_transition_allowed(stored,stale))
        self.assertFalse(profile_pin_usable(stale))
        reconfirm=deepcopy(stale)
        reconfirm['deliveryLocation']['addressBinding']['address']=stale['address']
        self.assertTrue(profile_pin_usable(reconfirm))
        self.assertTrue(profile_pin_transition_allowed(stale,reconfirm))
        removed=deepcopy(stale)
        del removed['deliveryLocation']
        self.assertTrue(profile_pin_transition_allowed(stale,removed))
        self.assertFalse(profile_pin_usable(removed))

    def test_exact_whole_map_replacement_reference_not_recursive_merge(self):
        stored=profile(deliveryLocation=bound_pin(source='device',accuracyMeters=25))
        new=profile(deliveryLocation=bound_pin())
        self.assertTrue(profile_pin_transition_allowed(stored,new))
        self.assertFalse(deep_equal(stored['deliveryLocation'],new['deliveryLocation']))
        bad=deepcopy(new)
        bad['deliveryLocation']['accuracyMeters']=25
        self.assertFalse(profile_pin_transition_allowed(stored,bad))
        self.assertTrue(profile_pin_usable(new))

    def test_new_test_sources_and_no_live_emulator_path(self):
        model=read('test/profile_location_binding_test.dart')
        widget=read('test/profile_delivery_location_test.dart')
        js=read('tools/rules_tests/rules.test.mjs')
        self.assertEqual(model.count("test('"),11)
        self.assertEqual(widget.count("testWidgets('"),12)
        self.assertEqual(js.count("\ntest('"),19)
        for token in ('demo-shopease-a3','127.0.0.1:8080','assertFails','deleteField()',
            'accuracyMeters: NaN',"user('bob')", 'unchanged malformed legacy'):
            self.assertIn(token,js)
        self.assertNotIn('shopease-20cd4',js)

if __name__ == '__main__':
    unittest.main(verbosity=2)
