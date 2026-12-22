#!/usr/bin/env python3
"""Phase 06 offline contracts and archive provenance; not native execution."""
import json
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path
import yaml
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]
def read(name):
    return (ROOT / name).read_text()

class NotificationChecks(unittest.TestCase):
    def test_phase05_provenance(self):
        unchanged = json.loads(read('docs/phase05_preserved_sha256.json'))
        changed = json.loads(read('docs/phase06_intentional_changes.json'))
        self.assertEqual(len(unchanged) + len(changed), 117)
        self.assertFalse(set(unchanged) & set(changed))
        verify_preserved(self, unchanged)
        for name, hashes in changed.items():
            self.assertNotEqual(hashes['before'], hashes['after'], name)
            verify_preserved(self, {name: hashes['after']})
        for name in ('firebase.json', 'firestore.rules', 'lib/firebase_options.dart', 'lib/services/order_service.dart', 'lib/screens/checkout_screen.dart', 'lib/screens/cart_screen.dart', 'lib/services/settings_service.dart', 'pubspec.lock'):
            self.assertIn(name, unchanged)

    def test_pinned_plugin_and_lock_disclosure(self):
        self.assertEqual(yaml.safe_load(read('pubspec.yaml'))['dependencies']['flutter_local_notifications'], '20.0.0')
        self.assertIn('flutter pub get', read('README.md'))
        self.assertIn('not regenerated', read('README.md'))

    def test_manifest_and_gradle(self):
        manifest = ET.fromstring(read('android/app/src/main/AndroidManifest.xml'))
        ns = '{http://schemas.android.com/apk/res/android}'
        perms = [p.get(ns+'name') for p in manifest.findall('uses-permission')]
        self.assertEqual(perms.count('android.permission.POST_NOTIFICATIONS'), 1)
        self.assertNotIn('android.permission.SCHEDULE_EXACT_ALARM', perms)
        self.assertEqual(manifest.find('application/activity').get(ns+'launchMode'), 'singleTop')
        gradle = read('android/app/build.gradle.kts')
        for text in ('maxOf(flutter.compileSdkVersion, 35)', 'maxOf(flutter.targetSdkVersion, 33)', 'isCoreLibraryDesugaringEnabled = true', 'coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")', 'JavaVersion.VERSION_17'):
            self.assertIn(text, gradle)

    def test_notification_icon_and_keep_resource(self):
        icon = ET.fromstring(read('android/app/src/main/res/drawable/ic_order_notification.xml'))
        self.assertEqual(icon.tag, 'vector')
        self.assertEqual(icon.find('path').get('{http://schemas.android.com/apk/res/android}fillColor'), '#FFFFFFFF')
        self.assertIn('@drawable/ic_order_notification', read('android/app/src/main/res/raw/keep_notifications.xml'))

    def test_native_channel_and_content(self):
        adapter = read('lib/services/android_order_notifications.dart')
        for phrase in ("channelId = 'orders'", "channelName = 'Orders'", "'Updates about your orders'", 'createNotificationChannel(', 'Importance.defaultImportance', "'Order placed'", "'Order $orderId: delivery in 3–5 days.'", 'autoCancel: true', 'onlyAlertOnce: true', 'tag: orderId', 'NotificationVisibility.private', '0xFF172A5A'):
            self.assertIn(phrase, adapter)

    def test_permission_and_startup(self):
        main = read('lib/main.dart')
        self.assertLess(main.index('await orderNotifications.initialize()'), main.index('runApp('))
        adapter = read('lib/services/android_order_notifications.dart')
        self.assertIn('requestNotificationsPermission()', adapter)
        self.assertIn('areNotificationsEnabled()', adapter)
        self.assertIn('kIsWeb || defaultTargetPlatform != TargetPlatform.android', adapter)
        service = read('lib/services/order_notifications.dart')
        self.assertLess(service.index('await _preferences.writeFlag(permissionKey)'), service.index('await _platform.requestPermission()'))
        self.assertIn('if (_permissionHandled) return;', service)
        self.assertIn('await _preferences.readFlag(permissionKey)', service)
        self.assertIn('unawaited(orderNotifications.requestPermissionOnce())', read('lib/screens/product_list_screen.dart'))

    def test_committed_receipt_trigger(self):
        wrapper = read('lib/services/notifying_order_repository.dart')
        self.assertLess(wrapper.index('await _orders.placeOrder(attemptId, draft)'), wrapper.index('unawaited(_notifications.notifyOrder(receipt.id'))
        self.assertIn('return receipt;', wrapper)
        self.assertNotIn('runTransaction', wrapper)
        host = read('lib/screens/product_list_screen.dart')
        self.assertIn('final orderRepository = NotifyingOrderRepository(', host)
        self.assertIn('OrderService(userId: user.uid), orderNotifications', host)
        self.assertIn('sessionIsCurrent: () => locationSession.isCurrent && !_redirecting && !_loggingOut', host)

    def test_duplicate_claim_and_failure_isolation(self):
        service = read('lib/services/order_notifications.dart')
        self.assertIn('!_inFlight.add(orderId)', service)
        self.assertIn('await _preferences.readFlag(key)', service)
        self.assertIn('!await _platform.enabled()', service)
        self.assertLess(service.index('await _preferences.writeFlag(key)'), service.index('await _platform.showOrder(orderId)'))
        self.assertIn('_inFlight.remove(orderId)', service)
        self.assertIn('catch (_)', service)
        adapter = read('lib/services/android_order_notifications.dart')
        self.assertIn('SharedPreferencesAsync()', adapter)
        self.assertIn('notificationId(orderId)', adapter)

    def test_tap_navigation_and_auth_guard(self):
        adapter = read('lib/services/android_order_notifications.dart')
        self.assertIn('onDidReceiveNotificationResponse:', adapter)
        self.assertIn('response.payload == openPayload', adapter)
        self.assertIn('payload: openPayload', adapter)
        host = read('lib/screens/product_list_screen.dart')
        self.assertIn('orderNotifications.taps.listen', host)
        self.assertIn('FirebaseAuth.instance.currentUser?.uid != _uid', host)
        self.assertIn('ModalRoute.of(context)?.isCurrent == true', host)
        self.assertIn('_notificationTaps?.cancel()', host)
        self.assertIn('_tab.value = 0;', host)
        self.assertIn('const ProductListScreen()', read('lib/screens/splash_screen.dart'))

    def test_prepared_tests(self):
        self.assertEqual(read('test/order_notifications_test.dart').count("test('"), 13)
        self.assertIn('failed transaction does not notify', read('test/order_notifications_test.dart'))

if __name__ == '__main__':
    unittest.main(verbosity=2)
