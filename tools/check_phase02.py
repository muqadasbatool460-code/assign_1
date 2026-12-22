#!/usr/bin/env python3
"""Offline navigation source/configuration contracts; does not execute Flutter."""
from preserved_files import verify_preserved
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def read(path):
    return (ROOT / path).read_text()

class NavigationChecks(unittest.TestCase):
    def test_phase01c_preserved_files(self):
        manifest = json.loads(read('docs/phase01c_preserved_sha256.json'))
        self.assertEqual(len(manifest), 78)
        verify_preserved(self, manifest)

    def test_single_navigation_host_and_destinations(self):
        source = read('lib/screens/main_navigation_host.dart')
        self.assertEqual(source.count('return Scaffold('), 1)
        self.assertEqual(source.count('NavigationDestination('), 3)
        for phrase in ('bottomNavigationBar: NavigationBar(', "label: 'Home'", "label: 'Profile'", "label: 'Orders'", 'appBar: widget.appBar', 'Icons.home', 'Icons.person'):
            self.assertIn(phrase, source)

    def test_default_selection_and_switching(self):
        source = read('lib/screens/main_navigation_host.dart')
        for phrase in ('int _selectedIndex = 0', 'selectedIndex: _selectedIndex', 'onDestinationSelected: widget.enabled ? _select : null', 'index == _selectedIndex', 'controller.value = index', 'setState(() => _selectedIndex = index)'):
            self.assertIn(phrase, source)

    def test_retained_tab_widget_state(self):
        source = read('lib/screens/main_navigation_host.dart')
        for phrase in ('IndexedStack(', 'index: _selectedIndex', 'TickerMode(enabled: _selectedIndex == 0, child: widget.home)', 'TickerMode(enabled: _selectedIndex == 1, child: widget.profile)'):
            self.assertIn(phrase, source)
        self.assertNotIn('Navigator.', source)
        self.assertNotIn('OrientationBuilder', source)

    def test_controller_lifecycle(self):
        source = read('lib/screens/main_navigation_host.dart')
        for phrase in ('addListener(_syncSelection)', 'removeListener(_syncSelection)', 'didUpdateWidget', 'void dispose()', 'super.dispose()'):
            self.assertIn(phrase, source)
        self.assertIn('_tab.dispose()', read('lib/screens/product_list_screen.dart'))

    def test_home_preserves_catalogue_and_greeting(self):
        landing = read('lib/screens/product_list_screen.dart')
        home = read('lib/screens/home_screen.dart')
        for phrase in ('home: HomeScreen(', 'profile: _profile!', 'repository: _repository, onAddToCart: _cart.addProduct'):
            self.assertIn(phrase, landing)
        for phrase in ('StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>', "['name']", "'Hi, $name'", 'Expanded(child: ProductCatalogue('):
            self.assertIn(phrase, home)
        self.assertNotIn('ProductCatalogue(', landing)
        self.assertEqual(home.count('ProductCatalogue('), 1)

    def test_profile_destination(self):
        source = read('lib/screens/profile_screen.dart')
        self.assertIn('class ProfileScreen extends StatefulWidget', source)
        self.assertIn("Text('Profile'", source)
        self.assertIn('profile: ProfileScreen(', read('lib/screens/product_list_screen.dart'))

    def test_auth_entry_and_toolbar_retained(self):
        for filename in ('splash_screen.dart', 'login_screen.dart', 'sign_up_screen.dart'):
            self.assertIn('const ProductListScreen()', read('lib/screens/' + filename))
        landing = read('lib/screens/product_list_screen.dart')
        for phrase in ('FirebaseAuth.instance.currentUser', 'if (user == null)', 'key: ValueKey(user.uid)', 'ValueNotifier<int>(0)', 'enabled: !_loggingOut', "tooltip: 'Open cart'", 'FirebaseAuth.instance.signOut()', 'pushAndRemoveUntil', "Text('Log out')"):
            self.assertIn(phrase, landing)

    def test_checkout_returns_home_only_on_success(self):
        cart = read('lib/screens/cart_screen.dart')
        landing = read('lib/screens/product_list_screen.dart')
        self.assertEqual(cart.count('widget.onOrderPlaced?.call()'), 1)
        self.assertLess(cart.index('if (receipt != null && mounted && ModalRoute.of(context)?.isCurrent == true && _sessionCurrent)'), cart.index('widget.onOrderPlaced?.call()'))
        self.assertLess(cart.index('widget.onOrderPlaced?.call()'), cart.index('Navigator.of(context).pop();'))
        self.assertIn('if (mounted && _uid == user.uid && !_redirecting &&', landing)
        self.assertRegex(landing, r'FirebaseAuth\.instance\.currentUser\?\.uid == user\.uid\) \{\s+_tab\.value = 0;')

    def test_brand_and_widget_tests(self):
        self.assertIn('colors.secondary.withValues(alpha: 0.35)', read('lib/screens/main_navigation_host.dart'))
        self.assertEqual(read('test/main_navigation_host_test.dart').count("testWidgets('"), 6)

if __name__ == '__main__':
    unittest.main(verbosity=2)
