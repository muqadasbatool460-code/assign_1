#!/usr/bin/env python3
"""Offline Phase 04 source/configuration contracts (not Dart execution)."""
import json
import unittest
from pathlib import Path
from preserved_files import verify_preserved, digest

ROOT = Path(__file__).resolve().parents[1]

def read(path):
    return (ROOT / path).read_text()

class ProfileChecks(unittest.TestCase):
    def test_phase03_provenance(self):
        unchanged = json.loads(read('docs/phase03_preserved_sha256.json'))
        changed = json.loads(read('docs/phase04_intentional_changes.json'))
        self.assertEqual(len(unchanged) + len(changed), 97)
        self.assertFalse(set(unchanged) & set(changed))
        verify_preserved(self, unchanged)
        for name, hashes in changed.items():
            self.assertNotEqual(hashes['before'], hashes['after'], name)
            verify_preserved(self, {name: hashes['after']})

    def test_authenticated_repository_injected_once_per_uid(self):
        host = read('lib/screens/product_list_screen.dart')
        for phrase in ('if (_uid != user.uid)', 'ProfileService(userId: user.uid)',
                       'key: ValueKey(user.uid)', 'profile: ProfileScreen(email: user.email',
                       'repository: _profileRepository, enabled: !_loggingOut'):
            self.assertIn(phrase, host)
        self.assertEqual(host.count('ProfileService('), 1)
        self.assertLess(host.index('if (_uid != user.uid)'), host.index('ProfileService('))

    def test_profile_owner_guard_and_server_load(self):
        service = read('lib/services/profile_service.dart')
        for phrase in ("_firestore.collection('users').doc(_uid)", '_auth.currentUser',
                       'user.uid != _uid', 'GetOptions(source: Source.server)',
                       'UserProfile.fromMap(doc.data()', 'if (!profile.isValid)'):
            self.assertIn(phrase, service)
        self.assertGreaterEqual(service.count('_checkSession();'), 6)

    def test_merge_preserves_existing_registration_fields(self):
        service = read('lib/services/profile_service.dart')
        model = read('lib/models/user_profile.dart')
        payload = model.split('Map<String, dynamic> toMap()')[1]
        for field in ('name', 'phone', 'city', 'address'):
            self.assertIn(f"'{field}': {field}", payload)
        for field in ('email', 'createdAt'):
            self.assertNotIn(f"'{field}'", payload)
        for phrase in ('runTransaction<void>', 'transaction.get(_user)', 'if (!existing.exists)',
                       "data['email'] = user.email", "data['createdAt'] = FieldValue.serverTimestamp()",
                       'transaction.set(_user, data)', 'transaction.update(_user, data)'):
            self.assertIn(phrase, service)
        self.assertLess(service.index('if (!existing.exists)'), service.index("data['email']"))
        self.assertLess(service.index('transaction.get(_user)'), service.index('transaction.set(_user'))

    def test_validation_and_legacy_profile(self):
        model = read('lib/models/user_profile.dart')
        for phrase in ("data[key] is String", 'name.trim()', 'phone.trim()',
                       'if (name.isEmpty)', "r'^03[0-9]{9}$'", 'validateCity',
                       'validateAddress', 'bool get isValid'):
            self.assertIn(phrase, model)

    def test_form_and_authenticated_read_only_email(self):
        screen = read('lib/screens/profile_screen.dart')
        self.assertIn('SelectableText(widget.email', screen)
        self.assertNotIn('Firebase', screen)
        for phrase in ("'Full name'", "'Phone (03xxxxxxxxx)'", "'City'", "'Street address'",
                       'Form(key: _form', 'UserProfile.validateName', 'UserProfile.validatePhone',
                       'UserProfile.validateCity', 'UserProfile.validateAddress', "'Save profile'",
                       'SingleChildScrollView', 'theme.colorScheme.primary'):
            self.assertIn(phrase, screen)

    def test_load_retry_save_feedback_and_duplicate_guard(self):
        screen = read('lib/screens/profile_screen.dart')
        for phrase in ('_loadFailed', 'else if (_loadFailed)', 'CircularProgressIndicator()',
                       'onPressed: widget.enabled ? _load : null', "'Retry'", '!_saving && !_picking',
                       'currentState?.validate()', 'enabled: _editable',
                       'onPressed: _editable ? _save : null',
                       "'Profile saved'", "'Could not save, try again'", 'Semantics(liveRegion: true'):
            self.assertIn(phrase, screen)
        self.assertLess(screen.index('_saving = true'), screen.index('await widget.repository.saveProfile'))

    def test_lifecycle_and_retained_tab_state(self):
        screen = read('lib/screens/profile_screen.dart')
        host = read('lib/screens/main_navigation_host.dart')
        self.assertGreaterEqual(screen.count('if (!mounted || generation != _generation || !_active) return;'), 4)
        for phrase in ('didUpdateWidget', 'oldWidget.repository != widget.repository',
                       '++_generation', '_generation++', '_name.dispose()', '_phone.dispose()',
                       '_city.dispose()', '_address.dispose()'):
            self.assertIn(phrase, screen)
        self.assertIn('IndexedStack(', host)
        self.assertIn('child: widget.profile', host)
        self.assertIn('required this.profile', host)

    def test_reference_rules_and_shopping_unchanged(self):
        unchanged = json.loads(read('docs/phase03_preserved_sha256.json'))
        for path in ('lib/main.dart', 'lib/firebase_options.dart', 'firestore.rules', 'firebase.json',
                     'pubspec.yaml', 'pubspec.lock', 'lib/screens/home_screen.dart',
                     'lib/screens/product_catalogue.dart', 'lib/screens/cart_screen.dart',
                     'lib/screens/checkout_screen.dart', 'lib/services/order_service.dart',
                     'lib/services/cart_service.dart', 'lib/screens/sign_up_screen.dart'):
            self.assertIn(path, unchanged)
        rules = read('firestore.rules')
        self.assertIn('allow update: if owner(uid)', rules)
        self.assertIn("affectedKeys().hasOnly(['name', 'phone', 'city', 'address', 'deliveryLocation'])", rules)

    def test_new_automated_tests_prepared(self):
        self.assertEqual(read('test/user_profile_test.dart').count("test('"), 6)
        tests = read('test/profile_screen_test.dart')
        self.assertEqual(tests.count("testWidgets('"), 9)
        for phrase in ('repo.data[\'email\']', "repo.data['createdAt']", 'failLoad', 'failSave',
                       'pendingSave', 'repo.loads, 1', 'old.pendingLoad!.complete', 'tester.takeException()'):
            self.assertIn(phrase, tests)

if __name__ == '__main__':
    unittest.main(verbosity=2)
