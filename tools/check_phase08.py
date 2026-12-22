#!/usr/bin/env python3
"""Phase 08 offline checks: source, configuration, provenance and contrast.
Not Flutter execution or Firebase rules evaluation.
"""
import hashlib
import json
import unittest
from pathlib import Path
import yaml
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]
def read(name): return (ROOT / name).read_text()

class AuditChecks(unittest.TestCase):
    def test_phase07_provenance(self):
        unchanged = json.loads(read('docs/phase07_preserved_sha256.json'))
        changed = json.loads(read('docs/phase08_intentional_changes.json'))
        self.assertEqual(len(unchanged) + len(changed), 140)
        self.assertFalse(set(unchanged) & set(changed))
        verify_preserved(self, unchanged)
        for name, hashes in changed.items():
            self.assertNotEqual(hashes['before'], hashes['after'])
            verify_preserved(self, {name: hashes['after']})
        for name in ('firebase.json', 'lib/firebase_options.dart', 'pubspec.yaml', 'pubspec.lock',
                     'lib/services/order_service.dart', 'lib/services/profile_service.dart',
                     'lib/services/android_order_notifications.dart'):
            self.assertIn(name, unchanged)

    def test_registration_recovery_and_reset_guard(self):
        signup = read('lib/screens/sign_up_screen.dart')
        self.assertLess(signup.index('createUserWithEmailAndPassword'), signup.index('var profileSaved = true'))
        self.assertLess(signup.index('profileSaved = false'), signup.index('Account created. Open Profile'))
        self.assertIn('PopScope(canPop: !_loading', signup)
        login = read('lib/screens/login_screen.dart')
        self.assertIn('if (_loading || _resetting) return;', login)
        self.assertLess(login.index('_resetting = true'), login.index('sendPasswordResetEmail'))
        self.assertIn('if (mounted) setState(() => _resetting = false)', login)
        self.assertIn('name.length > 120', read('lib/utils/auth_validators.dart'))

    def test_external_session_invalidation(self):
        host = read('lib/screens/product_list_screen.dart')
        self.assertIn('authStateChanges().listen', host)
        self.assertIn('user?.uid == _uid', host)
        self.assertIn('_authChanges?.cancel()', host)
        self.assertGreaterEqual(host.count('pushAndRemoveUntil'), 2)
        self.assertRegex(host, r'FirebaseAuth\.instance\.currentUser\?\.uid == user\.uid\) \{\s+_tab\.value = 0;')
        self.assertIn('if (ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).pop(receipt)', read('lib/screens/checkout_screen.dart'))
        self.assertIn('receipt != null && mounted && ModalRoute.of(context)?.isCurrent == true', read('lib/screens/cart_screen.dart'))

    def test_cart_bounds(self):
        model = read('lib/models/cart_item.dart')
        for s in ('maxQuantity = 500', 'value <= maxQuantity', 'quantity! <= maxQuantity', 'maxDistinctProducts = 100', 'items.length <= maxDistinctProducts'):
            self.assertIn(s, model)
        svc = read('lib/services/cart_service.dart')
        self.assertIn('quantity >= CartItem.maxQuantity', svc)
        self.assertIn('next > CartItem.maxQuantity', svc)
        ui = read('lib/screens/cart_screen.dart')
        self.assertIn('item.quantity! >= CartItem.maxQuantity', ui)
        self.assertIn('Future<CartContents>.sync', ui)
        self.assertIn('Orders can contain at most 100 distinct products', ui)
        self.assertIn('request.resource.data.quantity <= 500', read('firestore.rules'))

    def test_reference_rules_hardened(self):
        rules = read('firestore.rules')
        for s in ('request.resource.data.email == request.auth.token.email',
                  "affectedKeys().hasOnly(['name', 'phone', 'city', 'address', 'deliveryLocation'])",
                  'validProfileFields(request.resource.data)', 'request.resource.data.createdAt == request.time',
                  "data.get('phone', '')", 'allow update: if owner(uid)', 'allow read: if owner(uid)'):
            self.assertIn(s, rules)
        self.assertNotIn('firestore', json.loads(read('firebase.json')))
        self.assertIn('Client orders are immutable', rules)

    def test_brand_contrast(self):
        def luminance(hex):
            values = [int(hex[i:i+2], 16)/255 for i in (0,2,4)]
            values = [v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4 for v in values]
            return sum(a*b for a,b in zip(values, (.2126,.7152,.0722)))
        theme = read('lib/theme/app_theme.dart')
        for color in ('172A5A','F4AB3E','9DBBE3'):
            self.assertIn('0xFF'+color, theme)
        for fg, bg in [('FFFFFF','172A5A'), ('172A5A','9DBBE3'), ('172A5A','F4AB3E')]:
            a,b = sorted([luminance(fg),luminance(bg)])
            self.assertGreaterEqual((b+.05)/(a+.05), 4.5)
        for s in ('onPrimaryContainer: dark ? lightBlue : navy', 'onSecondaryContainer: navy', 'AppBarThemeData(', 'Size(48, 50)'):
            self.assertIn(s, theme)

    def test_responsive_catalogue_and_auth(self):
        catalogue = read('lib/screens/product_catalogue.dart')
        for s in ('return CustomScrollView', 'SliverToBoxAdapter(child: header)', 'SliverGrid(', 'GridView.builder', 'Refresh products', 'result.skipped > 0'):
            self.assertIn(s, catalogue)
        for name in ('login_screen','sign_up_screen'):
            self.assertIn('maxWidth: 520', read('lib/screens/'+name+'.dart'))
        self.assertIn('SingleChildScrollView', read('lib/screens/splash_screen.dart'))
        self.assertIn('maxLines: 2', read('lib/widgets/product_card.dart'))

    def test_wrapping_and_scrollable_order_ui(self):
        for name in ('checkout_screen', 'order_detail_screen'):
            source = read('lib/screens/'+name+'.dart')
            self.assertIn('Wrap(spacing: 16, runSpacing: 4', source)
            self.assertNotIn('trailing: Text(formatPkr(item.lineTotalPaisa))', source)
        history = read('lib/screens/orders_screen.dart')
        for s in ('CustomScrollView', 'SliverList', 'SliverFillRemaining', 'Showing cached orders', 'history.invalidCount'):
            self.assertIn(s, history)

    def test_build_requirements_and_lock_disclosure(self):
        gradle = read('android/settings.gradle.kts')
        self.assertIn('version "9.1.1"', gradle)
        self.assertIn('version "2.4.10"', gradle)
        self.assertIn('gradle-9.3.1-all.zip', read('android/gradle/wrapper/gradle-wrapper.properties'))
        self.assertIn('android.builtInKotlin=false', read('android/gradle.properties'))
        pub = yaml.safe_load(read('pubspec.yaml'))
        self.assertEqual(pub['dependencies']['flutter_local_notifications'], '20.0.0')
        for s in ('not regenerated', 'flutter pub get', 'Flutter SDK', 'wrapper'):
            self.assertIn(s, read('README.md'))

    def test_audit_matrix_and_prepared_tests(self):
        audit = read('docs/PHASE_08_AUDIT.md')
        for s in ('Step 1','Step 2','Step 3','Step 4','Step 5','Bonus','Git/report','None of these emulator rules cases were executed'):
            self.assertIn(s, audit)
        tests = read('test/phase08_audit_test.dart')
        self.assertEqual(tests.count("test('"), 4)
        self.assertEqual(tests.count("testWidgets('"), 2) # first iterates light/dark
        self.assertIn('Brightness.values', tests)
        self.assertIn('TextScaler.linear(2)', tests)

if __name__ == '__main__': unittest.main(verbosity=2)
