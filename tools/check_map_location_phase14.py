"""Phase 14 offline source/provenance checks, not Flutter or native execution."""
import hashlib
import json
import unittest
from pathlib import Path
import yaml
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]
def read(name): return (ROOT/name).read_text(encoding='utf-8')

class Phase14SourceChecks(unittest.TestCase):
    def test_exact_input_and_documented_changes(self):
        old = json.loads(read('docs/map_location/phase14_input_sha256.json'))
        changes = json.loads(read('docs/phase14_intentional_changes.json'))
        self.assertEqual(len(old),211)
        self.assertEqual(set(changes),{
            'lib/models/delivery_location.dart','lib/screens/device_location_screen.dart',
            'lib/screens/location_picker_preview_screen.dart','lib/screens/manual_location_picker_screen.dart',
            'lib/services/manual_pin_selection.dart','lib/widgets/delivery_map.dart',
            'lib/widgets/settings_section.dart','pubspec.yaml','tools/check_baseline.py',
            'tools/check_map_location_phase10.py','tools/check_map_location_phase11.py',
            'tools/check_map_location_phase12.py','tools/check_map_location_phase13.py'})
        for name, change in changes.items():
            self.assertEqual(old[name],change['before'])
            self.assertNotEqual(change['before'],change['after'])
        verify_preserved(self,old)

    def test_dependency_approval_and_base_lock_unchanged(self):
        pub = yaml.safe_load(read('pubspec.yaml'))
        contract = json.loads(read('docs/map_location/phase10_contract.json'))
        for group in contract['candidateDependencies'].values():
            for name,version in group.items():
                self.assertEqual(pub['dependencies'][name], '14.0.2' if name == 'geolocator' else version)
        self.assertNotIn('dependency_overrides',pub)
        self.assertEqual(pub['version'],'3.1.0+4')
        old=json.loads(read('docs/map_location/phase14_input_sha256.json'))
        for name in ('pubspec.lock','android/app/src/main/AndroidManifest.xml',
                     'android/app/build.gradle.kts','lib/services/geolocator_device_location.dart'):
            if name == 'android/app/src/main/AndroidManifest.xml':
                verify_preserved(self, {name: old[name]})
            else:
                verify_preserved(self, {name: old[name]})

    def test_strict_device_and_manual_core_contract(self):
        model=read('lib/models/delivery_location.dart')
        for token in ("source = 'manualPin'","source = 'device'",
                      'accuracyMeters = null','value.isFinite && value > 0',
                      'maxAccuracyMeters = 20100000.0','if (source is! String)',
                      "if (source != 'device') return null",
                      'value.length != 4','accuracy is! num',
                      "'accuracyMeters': ?accuracyMeters",
                      'coordinate == other.coordinate && source == other.source'):
            self.assertIn(token,model)
        self.assertNotIn('clamp(',model)

    def test_gps_draft_requires_real_ready_map_freshness_and_confirm(self):
        draft=read('lib/services/manual_pin_selection.dart')
        for token in ('scope != PinSelectionScope.delivery','!fix.coordinate.displayable',
                      '!fix.isFresh(_now())', 'deviceFixExpired',
                      'canSelect && _candidate != null && !deviceFixExpired',
                      'DeliveryLocation.device(fix.coordinate, accuracyMeters: fix.accuracyMeters)',
                      '_deviceFix = null','DeliveryLocation.manual(coordinate)',
                      'if (!canConfirm || candidate == null) return null',
                      'isClassroom ? null : _location'):
            self.assertIn(token,draft)

    def test_recenter_one_shot_configured_only(self):
        ui=read('lib/screens/manual_location_picker_screen.dart')
        for token in ('picker-current-location','!_assistance || !_draft.canSelect',
                      'await service.acquire()', 'generation != _gpsGeneration',
                      'identical(service, _location)', '_draft.selectDevice(fix)',
                      'MapViewport(fix.coordinate.latitude, fix.coordinate.longitude',
                      'fix.needsRefinement ? 13.0 : 16.0','cameraRequest: _assistance ? _cameraRequest : null'):
            self.assertIn(token,ui)
        surface=read('lib/widgets/delivery_map.dart')
        for token in ('widget.config.isDemo || !_selectionReady',
                      'identical(widget.cameraRequest, request)',
                      'widget.selectedPin?.latitude != request.latitude',
                      'widget.selectedPin?.longitude != request.longitude',
                      '_port?.move(request)', '!identical(request, oldWidget.cameraRequest)'):
            self.assertIn(token,surface)
        self.assertNotIn('Geolocator.',surface)

    def test_generation_lifecycle_and_manual_override(self):
        ui=read('lib/screens/manual_location_picker_screen.dart')
        for token in ('_gpsGeneration++','_location?.cancel()', '_location?.clear()',
                      'WidgetsBinding.instance.removeObserver(this)',
                      
                      'LocationStatus.requestingPermission','_expiry?.cancel()',
                      'fix.timestamp.add(DeviceLocationFix.maxSampleAge)',
                      'session.changes.listen','_draft.cancel()',
                      'coordinate != _draft.candidate','!identical(draft, _draft)',
                      'onPopInvokedWithResult', '_detachLocation()'):
            self.assertIn(token,ui)
        manual=ui.split('void _select(',1)[1].split('Future<void> _useCurrentLocation',1)[0]
        self.assertIn('_stopGps()',manual)
        self.assertIn('_cameraRequest = null',manual)

    def test_native_geocoder_separate_opt_in_no_public_api(self):
        native=read('lib/services/native_address_geocoder.dart')
        for token in ('approved && !kIsWeb','TargetPlatform.android',
                      'if (!supported || !coordinate.displayable)',
                      'Geocoding().placemarkFromCoordinates(',
                      'coordinate.latitude, coordinate.longitude',
                      'static bool _inFlight', "'IO_ERROR'",'AddressLookupError.offline'):
            self.assertIn(token,native)
        for token in ('locationFromAddress(', 'placemarkFromAddress(', 'http://','https://',
                      'nominatim', 'print(', 'firebase'):
            self.assertNotIn(token,native.lower() if token=='nominatim' else native)
        preview=read('lib/screens/location_picker_preview_screen.dart')
        self.assertIn('if (_config.available && !_config.isDemo) {',preview)
        self.assertIn("bool.fromEnvironment('SHOPEASE_GEOCODER_APPROVED')",preview)
        self.assertIn('FirebaseLocationSession.capture()',preview)

    def test_lookup_debounce_timeout_rate_limit_and_stale_guards(self):
        c=read('lib/services/address_lookup_controller.dart')
        for token in ('Duration(milliseconds: 300)','Duration(seconds: 8)',
                      'Duration(seconds: 2)','_generation++',
                      'generation == _generation','await Future<void>.delayed(debounce)',
                      'if (!_active(generation)) return;','_native(pin).timeout(timeout)',
                      '!_nativeBusy','_nativeBusy = false','AddressLookupStatus.ambiguous',
                      'AddressLookupStatus.empty','AddressLookupStatus.rateLimited',
                      'AddressLookupStatus.offline'):
            self.assertIn(token,c)
        init=c.split('final AddressGeocoder? geocoder',1)[0]
        self.assertNotIn('.reverse(',init)

    def test_review_explicit_choice_preserves_text_and_partial_results(self):
        review=read('lib/screens/delivery_address_review_screen.dart')
        for token in ('address-lookup','address-confirm','address-city','address-street',
                      'onPressed: _lookup.canLookup ? _lookup.lookup : null',
                      'if (suggestion.city.isNotEmpty) _city.text = suggestion.city',
                      'if (suggestion.street.isNotEmpty) _street.text = suggestion.street',
                      'Use suggestion','Use reviewed address','AddressReviewResult(address)',
                      '_lookup.cancel()','_sessionChanges.cancel()','_city.clear()',
                      'Semantics(liveRegion: true'):
            self.assertIn(token,review)
        apply=review.split('void _apply(',1)[1].split('void _confirm(',1)[0]
        self.assertIn('_lookup.suggestions.contains(suggestion)',apply)
        mapper=read('lib/services/address_geocoder.dart')
        self.assertIn('if (road.isNotEmpty)',mapper)
        self.assertIn('if (result.length == 5) break',mapper)
        draft=read('lib/services/manual_pin_selection.dart')
        self.assertIn('if (_candidate != coordinate && _address != null) _reviewedAddress = false',draft)
        self.assertIn('coordinate != _candidate',draft)
        self.assertIn('&& _reviewedAddress ? _address : null',draft)
        self.assertIn('initialAddress',draft)

    def test_existing_commerce_and_no_location_storage(self):
        old=json.loads(read('docs/map_location/phase14_input_sha256.json'))
        # Only Phase 15 profile/host/rule files may evolve via the manifest chain.
        verify_preserved(self, {name: old[name] for name in
            ('firestore.rules','lib/screens/profile_screen.dart','lib/screens/product_list_screen.dart',
             'lib/models/user_profile.dart','lib/services/profile_service.dart',
             'lib/screens/checkout_screen.dart','lib/models/order.dart')})
        for name in ('firebase.json','lib/firebase_options.dart','lib/theme/app_theme.dart',
                     'lib/services/order_service.dart',
                     'lib/services/cart_service.dart','lib/widgets/map_surface.dart',
                     'lib/services/location_service.dart'):
            if name in ('lib/services/cart_service.dart','lib/widgets/map_surface.dart',
                        'lib/services/location_service.dart'):
                verify_preserved(self, {name: old[name]})
            else:
                verify_preserved(self, {name: old[name]})
        for name in ('lib/models/delivery_address_draft.dart',
                     'lib/services/address_lookup_controller.dart','lib/services/native_address_geocoder.dart',
                     'lib/screens/delivery_address_review_screen.dart','lib/screens/manual_location_picker_screen.dart'):
            for forbidden in ('cloud_firestore','SharedPreferences','saveProfile(', 'placeOrder(', 'debugPrint('):
                self.assertNotIn(forbidden,read(name),name)
        self.assertIn('pickDeliverySelection(',read('lib/screens/manual_location_picker_screen.dart'))
        self.assertIn('liveAssistance: true',read('lib/widgets/settings_section.dart'))

    def test_test_sources_and_docs_exist(self):
        for name in ('test/phase14_delivery_selection_test.dart','test/address_lookup_controller_test.dart',
                     'test/phase14_picker_widget_test.dart','test/support/fake_address_geocoder.dart',
                     'MAP_LOCATION_PHASE14.md','docs/map_location/PHASE14_IMPLEMENTATION.md',
                     'docs/map_location/PHASE14_TEST_REPORT.md'):
            self.assertTrue((ROOT/name).is_file(),name)
        self.assertIn('map.port.moves',read('test/phase14_picker_widget_test.dart'))
        self.assertIn('c.setCandidate(pin(32,74))',read('test/address_lookup_controller_test.dart'))
        self.assertIn('draft.deviceFixExpired',read('test/phase14_delivery_selection_test.dart'))

if __name__ == '__main__':
    unittest.main(verbosity=2)
