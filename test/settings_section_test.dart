// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/main.dart';
import 'package:shopease/services/settings_actions.dart';
import 'package:shopease/services/settings_service.dart';
import 'package:shopease/screens/profile_screen.dart';
import 'package:shopease/widgets/settings_section.dart';
import 'package:shopease/screens/main_navigation_host.dart';
import 'settings_service_test.dart' show MemoryThemePreferences;
import 'profile_screen_test.dart' show MemoryProfile, enter, value;

class FakeActions implements SettingsActions {
  int shares = 0, contacts = 0;
  bool available = true, failShare = false;
  @override
  Future<void> shareShopEase(Rect? origin) async {
    shares++;
    if (failShare) throw StateError('share failed');
  }
  @override
  Future<bool> contactSupport() async {
    contacts++;
    return available;
  }
}

Finder setting(String id) => find.byKey(ValueKey('settings-$id'));

Widget page(ThemeSettings settings, FakeActions actions,
    {Future<void> Function()? onLogout}) => ShopEaseApp(settings: settings,
  home: Scaffold(body: SettingsSection(enabled: true, actions: actions,
    onLogout: onLogout ?? () async {})));

Future<void> click(WidgetTester tester, String id) async {
  await tester.ensureVisible(setting(id));
  await tester.tap(setting(id));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('dark switch updates root MaterialApp and can switch back', (tester) async {
    final settings = ThemeSettings(MemoryThemePreferences());
    await tester.pumpWidget(page(settings, FakeActions()));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(setting('dark-mode'))).brightness, Brightness.light);
    await click(tester, 'dark-mode');
    expect(Theme.of(tester.element(setting('dark-mode'))).brightness, Brightness.dark);
    await click(tester, 'dark-mode');
    expect(Theme.of(tester.element(setting('dark-mode'))).brightness, Brightness.light);
    await tester.pumpWidget(const SizedBox());
    settings.dispose();
  });
  testWidgets('restored preference applies on initial build', (tester) async {
    final settings = ThemeSettings(MemoryThemePreferences()..value = true);
    await settings.restore();
    await tester.pumpWidget(page(settings, FakeActions()));
    await tester.pumpAndSettle();
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode, ThemeMode.dark);
    expect(tester.widget<SwitchListTile>(setting('dark-mode')).value, isTrue);
    await tester.pumpWidget(const SizedBox());
    settings.dispose();
  });
  testWidgets('failed theme save retains old switch and shows error', (tester) async {
    final settings = ThemeSettings(MemoryThemePreferences()..failWrite = true);
    await tester.pumpWidget(page(settings, FakeActions()));
    await click(tester, 'dark-mode');
    expect(tester.widget<SwitchListTile>(setting('dark-mode')).value, isFalse);
    expect(find.text('Could not save dark mode. Please try again.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    settings.dispose();
  });
  testWidgets('share and support invoke injected platform actions', (tester) async {
    final settings = ThemeSettings(MemoryThemePreferences());
    final actions = FakeActions();
    await tester.pumpWidget(page(settings, actions));
    await click(tester, 'share');
    await click(tester, 'support');
    expect(actions.shares, 1);
    expect(actions.contacts, 1);
    await tester.pumpWidget(const SizedBox());
    settings.dispose();
  });
  testWidgets('missing email application shows fallback', (tester) async {
    final settings = ThemeSettings(MemoryThemePreferences());
    final actions = FakeActions()..available = false;
    await tester.pumpWidget(page(settings, actions));
    await click(tester, 'support');
    expect(find.text('No email app found'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    settings.dispose();
  });
  testWidgets('share failure is handled and logout delegates to host', (tester) async {
    final settings = ThemeSettings(MemoryThemePreferences());
    final actions = FakeActions()..failShare = true;
    int logoutCalls = 0;
    await tester.pumpWidget(page(settings, actions, onLogout: () async { logoutCalls++; }));
    await click(tester, 'share');
    expect(find.text('Could not open sharing. Please try again.'), findsOneWidget);
    await click(tester, 'logout');
    expect(logoutCalls, 1);
    await tester.pumpWidget(const SizedBox());
    settings.dispose();
  });
  testWidgets('profile draft and selected tab survive theme change', (tester) async {
    final settings = ThemeSettings(MemoryThemePreferences());
    final repo = MemoryProfile();
    await tester.pumpWidget(ShopEaseApp(settings: settings,
      home: MainNavigationHost(orders: const SizedBox(), appBar: AppBar(title: const Text('ShopEase')),
        home: const Center(child: Text('Catalogue')),
        profile: ProfileScreen(email: 'auth@example.com', repository: repo, onLogout: () async {}))));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Profile')));
    await tester.pumpAndSettle();
    await enter(tester, 'name', 'Unsaved name');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await click(tester, 'dark-mode');
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 1);
    expect(value(tester, 'name'), 'Unsaved name');
    expect(repo.loads, 1);
    await tester.pumpWidget(const SizedBox());
    settings.dispose();
  });
}
