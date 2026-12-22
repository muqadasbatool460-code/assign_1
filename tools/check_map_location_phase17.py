"""Historical order destination offline source/provenance checks.

Source/contract verification only, not Flutter, Firebase emulator or live UI.
"""
import hashlib
import json
from pathlib import Path
import unittest
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

def sha(name):
    return hashlib.sha256((ROOT / name).read_bytes()).hexdigest()


class Phase17Checks(unittest.TestCase):
    def test_exact_phase16_input_preserved_through_documented_changes(self):
        old = json.loads(read('docs/map_location/phase17_input_sha256.json'))
        changes = json.loads(read('docs/phase17_intentional_changes.json'))
        self.assertEqual(len(old), 243)
        self.assertEqual(set(changes), {
            'lib/models/order_history.dart', 'lib/screens/order_detail_screen.dart',
            'lib/screens/orders_screen.dart', 'lib/screens/product_list_screen.dart',
            'lib/widgets/delivery_map.dart', 'tools/check_map_location_phase11.py',
            'tools/check_map_location_phase12.py', 'tools/check_map_location_phase15.py',
            'tools/check_map_location_phase16.py', 'tools/check_phase07.py',
        })
        for name, change in changes.items():
            self.assertEqual(old[name], change['before'])
            self.assertNotEqual(change['before'], change['after'])
        verify_preserved(self, old)

    def test_unmodified_checkout_profile_security_dependencies_and_brand(self):
        old = json.loads(read('docs/map_location/phase17_input_sha256.json'))
        for name in ('lib/models/order.dart', 'lib/models/delivery_location.dart',
                     'lib/models/profile_location_binding.dart', 'lib/models/user_profile.dart',
                     'lib/screens/checkout_screen.dart', 'lib/screens/cart_screen.dart',
                     'lib/screens/profile_screen.dart', 'lib/screens/main_navigation_host.dart',
                     'lib/screens/manual_location_picker_screen.dart', 'lib/screens/device_location_screen.dart',
                     'lib/services/order_service.dart', 'lib/services/order_history_service.dart',
                     'lib/services/order_notifications.dart', 'lib/services/notifying_order_repository.dart',
                     'lib/services/android_order_notifications.dart', 'lib/services/profile_service.dart',
                     'lib/services/firebase_location_session.dart', 'lib/services/location_service.dart',
                     'lib/services/map_provider.dart', 'lib/widgets/map_surface.dart',
                     'lib/widgets/location_pin_preview.dart', 'lib/theme/app_theme.dart',
                     'lib/main.dart', 'firestore.rules', 'firebase.json', 'firebase.emulator.json',
                     'lib/firebase_options.dart', 'pubspec.yaml', 'pubspec.lock',
                     'tools/rules_tests/rules.test.mjs',
                     'android/app/src/main/AndroidManifest.xml', 'android/app/build.gradle.kts'):
            if name in ('pubspec.yaml','lib/screens/cart_screen.dart','lib/screens/manual_location_picker_screen.dart',
                        'lib/services/location_service.dart','lib/widgets/map_surface.dart','lib/main.dart',
                        'firestore.rules','tools/rules_tests/rules.test.mjs',
                        'android/app/src/main/AndroidManifest.xml','lib/screens/profile_screen.dart',
                        'lib/screens/device_location_screen.dart'):
                verify_preserved(self, {name: old[name]})
            else:
                verify_preserved(self, {name: old[name]})

    def test_optional_core_pin_never_invalidates_otherwise_valid_record(self):
        source = read('lib/models/order_history.dart')
        for check in ("DeliveryLocation.tryFromMap(deliveryMap['deliveryLocation'])",
                      'deliveryLocation: pin', 'final bool hasUnusableDeliveryLocation',
                      "deliveryMap.containsKey('deliveryLocation') && pin == null",
                      'if (!delivery.isValid) invalid();',
                      'items = List.unmodifiable(items)', "data['totalPaisa'] != total",
                      "data['itemCount'] != count", 'rawItems.length > 100'):
            self.assertIn(check, source)
        self.assertNotIn('addressBinding', source)
        self.assertNotIn('if (pin == null) invalid()', source)

    def test_history_route_preserves_original_address_and_summary(self):
        detail = read('lib/screens/order_detail_screen.dart')
        for check in ('order.id', 'order.createdAt', 'order.status', 'order.items',
                      'item.unitPricePaisa', 'item.lineTotalPaisa', 'order.totalPaisa',
                      'order.delivery.name', 'order.delivery.phone', 'order.delivery.city',
                      'order.delivery.address', 'OrderDestinationSection(order: order'):
            self.assertIn(check, detail)
        section = read('lib/widgets/order_destination_section.dart')
        for check in ('widget.order.delivery.deliveryLocation?.coordinate',
                      'widget.order.hasUnusableDeliveryLocation',
                      'No map pin was saved for this order',
                      'The saved pin could not be read',
                      'Profile changes do not update past orders.',
                      'LocationPinPreview(coordinate: pin', 'order-view-map', 'order-open-maps'):
            self.assertIn(check, section)

    def test_history_map_private_provider_only_and_consent_before_surface(self):
        source = read('lib/widgets/delivery_map.dart')
        route = read('lib/screens/order_destination_map_screen.dart')
        section = read('lib/widgets/order_destination_section.dart')
        for check in ('!widget.config.isDemo && widget.historicalDestination!.displayable',
                      'if (!_available || !_consented) return _gate(context);',
                      'if (!mounted || !_available) return;',
                      'if (!_consented && _historical)', '_viewport = _destinationViewport',
                      'Opening the map shares the area around the original delivery pin',
                      'oldWidget.historicalDestination != widget.historicalDestination',
                      '_consented = false', 'destinationIsActive'):
            self.assertIn(check, source)
        self.assertIn('pin != null && config.available && !config.isDemo', route)
        self.assertIn('widget.config.available && !widget.config.isDemo', section)
        self.assertIn('historicalDestination: pin', route)
        self.assertIn('final delivery = widget.order.delivery;', section)

    def test_historical_map_is_immutable_and_reuses_error_retry_controls(self):
        source = read('lib/widgets/delivery_map.dart')
        for check in ('selectedPin: _historical ? widget.historicalDestination',
                      'onPinTap: _historical || widget.onPinSelected == null ? null',
                      'bool get _selectionReady => !_historical',
                      'if (!_historical && widget.onPinSelected != null)',
                      'MapViewport(pin.latitude, pin.longitude, 15)',
                      'if (_available) _port?.move(_destinationViewport)',
                      'Recenter saved destination', 'map-retry',
                      'generation == _generation', '_timer?.cancel()',
                      'map-surface-$generation', 'initialViewport: _viewport'):
            self.assertIn(check, source)
        route = read('lib/screens/order_destination_map_screen.dart')
        self.assertIn('Original delivery address', route)
        self.assertIn('delivery.address', route)
        self.assertIn('delivery.city', route)
        self.assertIn('LocationPinPreview', route)
        self.assertNotIn('onPinSelected:', route)
        self.assertNotIn('cameraRequest:', route)

    def test_destination_only_external_link_requires_fresh_explicit_consent(self):
        source = read('lib/services/destination_maps.dart')
        section = read('lib/widgets/order_destination_section.dart')
        for check in ("Uri.https('www.google.com', '/maps/search/', {",
                      "'api': '1'", "'query': '${coordinate.latitude},${coordinate.longitude}'",
                      'if (!coordinate.displayable) return null',
                      'LaunchMode.externalApplication'):
            self.assertIn(check, source)
        self.assertNotIn('canLaunchUrl(', source)
        for check in ('showDialog<bool>', 'Google Maps will receive the saved delivery coordinates',
                      'order-confirm-external-map', 'confirmed != true || !mounted || !_active',
                      '!identical(order, widget.order)', 'widget.openMaps(uri)',
                      'if (!_active || _busy', 'ModalRoute.of(context)?.isCurrent != true',
                      'Could not open Maps. Use the saved delivery address instead.'):
            self.assertIn(check, section)
        self.assertLess(section.index('await showDialog<bool>'), section.index('await widget.openMaps(uri)'))

    def test_owner_session_propagation_and_sticky_fail_closed_guard(self):
        host = read('lib/screens/product_list_screen.dart')
        orders = read('lib/screens/orders_screen.dart')
        detail = read('lib/screens/order_detail_screen.dart')
        guard = read('lib/widgets/order_session_guard.dart')
        section = read('lib/widgets/order_destination_section.dart')
        route = read('lib/screens/order_destination_map_screen.dart')
        self.assertIn('orders: OrdersScreen(repository: _historyRepository,\n        locationSession: _profileLocationSession)', host)
        self.assertIn('OrderSessionGuard(', orders)
        self.assertIn('if (_opening || !isActive()', orders)
        self.assertIn('locationSession: session', orders)
        self.assertIn('OrderSessionGuard(session: locationSession', detail)
        self.assertIn('isActive: isActive, session: locationSession', detail)
        self.assertIn('final session = widget.session;', section)
        self.assertIn('config: config, session: session', section)
        self.assertIn('OrderSessionGuard(session: session', route)
        self.assertIn('destinationIsActive: isActive', route)
        for check in ('mounted && !_ended && (widget.session?.isCurrent ?? true)',
                      'session?.changes.listen', 'if (!current) _end();',
                      'onError: (Object _) => _end()', '_ended = true',
                      '_subscription?.cancel()', 'Your session has ended. Sign in again.'):
            self.assertIn(check, guard)
        self.assertEqual(guard.count('_ended = false'), 1)

    def test_no_new_gps_profile_write_logging_or_user_identity_payload(self):
        for name in ('lib/models/order_history.dart', 'lib/screens/order_detail_screen.dart',
                     'lib/screens/order_destination_map_screen.dart',
                     'lib/widgets/order_destination_section.dart',
                     'lib/widgets/order_session_guard.dart', 'lib/services/destination_maps.dart'):
            source = read(name)
            for forbidden in ('cloud_firestore', 'firebase_auth', 'package:geolocator/', 'package:geocoding/',
                              'getCurrentPosition(', 'requestPermission(', 'loadProfile(',
                              'saveProfile(', 'placeOrder(', 'SharedPreferences', 'debugPrint(',
                              'print(', 'maps/dir/', 'origin=', 'apiKey'):
                self.assertNotIn(forbidden, source, name)

    def test_new_widget_and_model_tests_and_docs(self):
        unit = read('test/order_historical_location_test.dart')
        widgets = read('test/order_historical_location_widget_test.dart')
        self.assertEqual(unit.count("test('"), 9)
        self.assertEqual(widgets.count("testWidgets('"), 12)
        for check in ('map.spec!', 'spec.onPinTap, isNull', 'map.builds, 0',
                      'session.end()', 'FakeLocationSession', 'Brightness.dark',
                      'const Size(320, 568)', 'order-confirm-external-map',
                      'old.onTileResult(true)', 'calls.single.queryParameters'):
            self.assertIn(check, widgets)
        for path in ('MAP_LOCATION_PHASE17.md', 'docs/map_location/PHASE17_IMPLEMENTATION.md',
                     'docs/map_location/PHASE17_TEST_REPORT.md'):
            self.assertTrue((ROOT / path).is_file(), path)


if __name__ == '__main__':
    unittest.main(verbosity=2)
