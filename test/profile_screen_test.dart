import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/user_profile.dart';
import 'package:shopease/screens/main_navigation_host.dart';
import 'package:shopease/screens/profile_screen.dart';
import 'package:shopease/services/profile_service.dart';
import 'map_preview_test.dart' show tapVisible;

class MemoryProfile implements ProfileRepository {
  final data = <String, dynamic>{'name': 'Ayesha', 'email': 'stored@example.com', 'createdAt': 123};
  Completer<UserProfile>? pendingLoad;
  Completer<void>? pendingSave;
  bool failLoad = false, failSave = false;
  int saves = 0, loads = 0;
  @override
  Future<UserProfile> loadProfile() async {
    loads++;
    if (failLoad) throw StateError('offline');
    if (pendingLoad != null) return await pendingLoad!.future;
    return UserProfile.fromMap(data);
  }
  @override
  Future<void> saveProfile(UserProfile profile) async {
    saves++;
    if (failSave) throw StateError('offline');
    if (pendingSave != null) await pendingSave!.future;
    data.addAll(profile.toMap());
  }
}

Widget page(MemoryProfile repo, {String email = 'auth@example.com'}) => MaterialApp(
  home: Scaffold(body: ProfileScreen(email: email, repository: repo)));
Finder field(String name) => find.byKey(ValueKey('profile-$name'));
String value(WidgetTester tester, String name) =>
    tester.widget<TextFormField>(field(name)).controller!.text;
Future<void> enter(WidgetTester tester, String name, String text) async {
  await tester.ensureVisible(field(name));
  await tester.pump();
  await tester.enterText(field(name), text);
}
Future<void> save(WidgetTester tester) async {
  // Focus/keyboard scrolling may continue after entering the final field.
  // Let those animations finish before positioning and tapping the button.
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  final button = field('save');
  await Scrollable.ensureVisible(tester.element(button), alignment: 0.5);
  await tester.pumpAndSettle();
  expect(button.hitTestable(), findsOneWidget);
  await tester.tap(button);
  await tester.pump();
}
Finder tab(String label) => find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

void main() {
  testWidgets('loads signup name and authenticated read-only email', (tester) async {
    final repo = MemoryProfile();
    await tester.pumpWidget(page(repo));
    await tester.pumpAndSettle();
    expect(tester.widget<SelectableText>(field('email')).data, 'auth@example.com');
    expect(find.byType(TextFormField), findsNWidgets(4));
    expect(value(tester, 'name'), 'Ayesha');
    expect(value(tester, 'phone'), '');
  });
  testWidgets('invalid name and phone block writes', (tester) async {
    final repo = MemoryProfile();
    await tester.pumpWidget(page(repo));
    await tester.pumpAndSettle();
    await enter(tester, 'name', ' ');
    await enter(tester, 'phone', '123');
    await save(tester);
    await tester.pumpAndSettle();
    expect(find.text('Enter your name'), findsOneWidget);
    expect(find.text('Enter 11 digits starting with 03'), findsOneWidget);
    expect(repo.saves, 0);
  });
  testWidgets('save merges fields and reload restores values', (tester) async {
    final repo = MemoryProfile();
    await tester.pumpWidget(page(repo));
    await tester.pumpAndSettle();
    await enter(tester, 'name', ' New Name ');
    await enter(tester, 'phone', '03001234567');
    await enter(tester, 'city', 'Lahore');
    await enter(tester, 'address', 'Street 4');
    await save(tester);
    await tester.pumpAndSettle();
    expect(find.text('Profile saved'), findsOneWidget);
    expect(repo.data['email'], 'stored@example.com');
    expect(repo.data['createdAt'], 123);
    expect(repo.data['name'], 'New Name');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(page(repo));
    await tester.pumpAndSettle();
    expect(value(tester, 'name'), 'New Name');
    expect(value(tester, 'phone'), '03001234567');
    expect(value(tester, 'city'), 'Lahore');
    expect(value(tester, 'address'), 'Street 4');
  });
  testWidgets('load failure hides unsafe empty form and retry works', (tester) async {
    final repo = MemoryProfile()..failLoad = true;
    await tester.pumpWidget(page(repo));
    await tester.pumpAndSettle();
    expect(field('save'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    repo.failLoad = false;
    await tapVisible(tester, find.text('Retry'));
    await tester.pumpAndSettle();
    expect(value(tester, 'name'), 'Ayesha');
    expect(repo.loads, 2);
  });
  testWidgets('failed save retains draft and can be retried', (tester) async {
    final repo = MemoryProfile()..failSave = true;
    await tester.pumpWidget(page(repo));
    await tester.pumpAndSettle();
    await enter(tester, 'phone', '03001234567');
    await save(tester);
    await tester.pumpAndSettle();
    expect(find.text('Could not save, try again'), findsOneWidget);
    expect(value(tester, 'phone'), '03001234567');
    repo.failSave = false;
    await save(tester);
    await tester.pumpAndSettle();
    expect(find.text('Profile saved'), findsOneWidget);
    expect(repo.saves, 2);
  });
  testWidgets('pending save blocks duplicates and edits', (tester) async {
    final repo = MemoryProfile()..pendingSave = Completer<void>();
    await tester.pumpWidget(page(repo));
    await tester.pumpAndSettle();
    await enter(tester, 'phone', '03001234567');
    await tester.ensureVisible(field('save'));
    final callback = tester.widget<ElevatedButton>(field('save')).onPressed!;
    callback();
    callback();
    await tester.pump();
    expect(repo.saves, 1);
    expect(tester.widget<ElevatedButton>(field('save')).onPressed, isNull);
    expect(tester.widget<TextFormField>(field('name')).enabled, isFalse);
    repo.pendingSave!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Profile saved'), findsOneWidget);
  });
  testWidgets('tab switches preserve unsaved and saved profile state', (tester) async {
    final repo = MemoryProfile();
    await tester.pumpWidget(MaterialApp(home: MainNavigationHost(orders: const SizedBox(), 
      appBar: AppBar(title: const Text('ShopEase')),
      home: const Center(child: Text('Catalogue')),
      profile: ProfileScreen(email: 'auth@example.com', repository: repo),
    )));
    await tester.pumpAndSettle();
    await tapVisible(tester, tab('Profile'));
    await tester.pumpAndSettle();
    await enter(tester, 'phone', '03001234567');
    await tapVisible(tester, tab('Home'));
    await tester.pumpAndSettle();
    await tapVisible(tester, tab('Profile'));
    await tester.pumpAndSettle();
    expect(value(tester, 'phone'), '03001234567');
    await save(tester);
    await tester.pumpAndSettle();
    await tapVisible(tester, tab('Home'));
    await tester.pumpAndSettle();
    await tapVisible(tester, tab('Profile'));
    await tester.pumpAndSettle();
    expect(value(tester, 'phone'), '03001234567');
    expect(repo.loads, 1);
    expect(repo.saves, 1);
  });
  testWidgets('repository replacement ignores older pending load', (tester) async {
    final old = MemoryProfile()..pendingLoad = Completer<UserProfile>();
    final next = MemoryProfile()..data['name'] = 'New account';
    await tester.pumpWidget(page(old));
    await tester.pump();
    await tester.pumpWidget(page(next, email: 'new@example.com'));
    await tester.pumpAndSettle();
    old.pendingLoad!.complete(UserProfile.fromMap({'name': 'Old account'}));
    await tester.pumpAndSettle();
    expect(value(tester, 'name'), 'New account');
    expect(tester.takeException(), isNull);
  });
  testWidgets('disposal during pending load or save is safe', (tester) async {
    final loading = MemoryProfile()..pendingLoad = Completer<UserProfile>();
    await tester.pumpWidget(page(loading));
    await tester.pumpWidget(const SizedBox());
    loading.pendingLoad!.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    final saving = MemoryProfile()..pendingSave = Completer<void>();
    await tester.pumpWidget(page(saving));
    await tester.pumpAndSettle();
    await enter(tester, 'phone', '03001234567');
    await save(tester);
    await tester.pumpWidget(const SizedBox());
    saving.pendingSave!.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
