#!/usr/bin/env python3
"""Phase 05 offline source/configuration checks; not Flutter execution."""
import json
import unittest
from pathlib import Path
import yaml
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]
def read(name):
    return (ROOT / name).read_text()

class SettingsChecks(unittest.TestCase):
    def test_phase04_provenance(self):
        unchanged = json.loads(read('docs/phase04_preserved_sha256.json'))
        changed = json.loads(read('docs/phase05_intentional_changes.json'))
        self.assertEqual(len(unchanged) + len(changed), 106)
        self.assertFalse(set(unchanged) & set(changed))
        verify_preserved(self, unchanged)
        for name, hashes in changed.items():
            self.assertNotEqual(hashes['before'], hashes['after'], name)
            verify_preserved(self, {name: hashes['after']})

    def test_dependencies_declared_and_resolution_disclosed(self):
        pub = yaml.safe_load(read('pubspec.yaml'))['dependencies']
        for package, version in {'shared_preferences':'^2.5.5', 'share_plus':'^12.0.2', 'url_launcher':'^6.3.2'}.items():
            self.assertEqual(pub[package], version)
        self.assertIn('flutter pub get', read('README.md'))
        self.assertIn('not regenerated', read('README.md'))

    def test_preference_and_startup(self):
        service = read('lib/services/settings_service.dart')
        for phrase in ('SharedPreferencesAsync()', "'dark_mode'", '_preferences.getBool(key)', '_preferences.setBool(key, value)', 'readDarkMode() ?? false'):
            self.assertIn(phrase, service)
        main = read('lib/main.dart')
        self.assertLess(main.index('await settings.restore()'), main.index('runApp('))
        self.assertIn('ThemeSettings(DeviceThemePreferences())', main)

    def test_theme_global_and_brand(self):
        main = read('lib/main.dart')
        theme = read('lib/theme/app_theme.dart')
        for phrase in ('ThemeSettingsScope(', 'ListenableBuilder(', 'themeMode: settings.darkMode ? ThemeMode.dark : ThemeMode.light', 'darkTheme: AppTheme.build(Brightness.dark)', 'home: child'):
            self.assertIn(phrase, main)
        for phrase in ('0xFF172A5A', '0xFFF4AB3E', '0xFF9DBBE3', 'brightness: brightness', 'onPrimary: dark ? navy : Colors.white'):
            self.assertIn(phrase, theme)
        self.assertIn('Theme.of(context).colorScheme.primary', read('lib/screens/login_screen.dart'))

    def test_write_failure_and_duplicate_guard(self):
        source = read('lib/services/settings_service.dart')
        self.assertIn('if (_disposed || _saving) return false;', source)
        self.assertLess(source.index('await _preferences.writeDarkMode(value)'), source.index('_darkMode = value;'))
        self.assertIn('if (!_disposed) notifyListeners();', source)
        self.assertIn('Could not save dark mode', read('lib/widgets/settings_section.dart'))

    def test_settings_below_profile_and_accessible_on_error(self):
        profile = read('lib/screens/profile_screen.dart')
        self.assertIn('SettingsSection(enabled: widget.enabled, onLogout: widget.onLogout!)', profile)
        self.assertLess(profile.index("'Save profile'"), profile.index('SettingsSection('))
        self.assertIn('],\n          if (widget.onLogout != null)', profile)
        section = read('lib/widgets/settings_section.dart')
        for label in ('Settings', 'Dark mode', 'Share ShopEase', 'Contact support', 'Log out'):
            self.assertIn(f"'{label}'", section)

    def test_native_share_contract(self):
        actions = read('lib/services/settings_actions.dart')
        for phrase in ('SharePlus.instance.share(ShareParams(', 'I shop on ShopEase. Try it!', 'sharePositionOrigin: origin'):
            self.assertIn(phrase, actions)
        self.assertIn('Could not open sharing', read('lib/widgets/settings_section.dart'))

    def test_native_support_contract(self):
        actions = read('lib/services/settings_actions.dart')
        for phrase in ("'SUPPORT_EMAIL'", "'support@shopease.pk'", "'ShopEase help'", "scheme: 'mailto'", 'Uri.encodeComponent(supportSubject)', 'launchUrl(supportUri()', 'LaunchMode.externalApplication'):
            self.assertIn(phrase, actions)
        self.assertIn('No email app found', read('lib/widgets/settings_section.dart'))

    def test_shared_logout_and_protected_state(self):
        host = read('lib/screens/product_list_screen.dart')
        self.assertEqual(host.count('FirebaseAuth.instance.signOut()'), 1)
        for phrase in ('onLogout: _logout', "if (value == 'logout') _logout()", 'pushAndRemoveUntil', 'if (_loggingOut) return;'):
            self.assertIn(phrase, host)
        nav = read('lib/screens/main_navigation_host.dart')
        self.assertIn('AbsorbPointer(', nav)
        self.assertIn('absorbing: !widget.enabled', nav)
        self.assertIn('IndexedStack(', nav)
        unchanged = json.loads(read('docs/phase04_preserved_sha256.json'))
        for name in ('firebase.json', 'firestore.rules', 'lib/firebase_options.dart', 'lib/services/order_service.dart', 'lib/services/cart_service.dart', 'lib/services/profile_service.dart', 'lib/screens/checkout_screen.dart', 'lib/screens/product_catalogue.dart', 'pubspec.lock'):
            self.assertIn(name, unchanged)

    def test_flutter_cases_prepared(self):
        self.assertEqual(read('test/settings_service_test.dart').count("test('"), 7)
        self.assertEqual(read('test/settings_section_test.dart').count("testWidgets('"), 7)

if __name__ == '__main__':
    unittest.main(verbosity=2)
