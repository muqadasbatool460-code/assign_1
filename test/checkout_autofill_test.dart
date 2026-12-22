import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/user_profile.dart';
import 'package:shopease/screens/checkout_screen.dart';
import 'package:shopease/services/profile_service.dart';
import 'checkout_screen_test.dart' show FakeOrders, cart;

class ProfileFake implements ProfileRepository {
  int loads = 0, saves = 0;
  bool fail = false;
  Completer<UserProfile>? pending;
  UserProfile profile = UserProfile(name: 'Ayesha', phone: '03001234567', city: 'Lahore', address: 'House 1');
  @override
  Future<UserProfile> loadProfile() async { loads++; if (fail) throw StateError('offline'); return pending == null ? profile : await pending!.future; }
  @override
  Future<void> saveProfile(UserProfile profile) async { saves++; }
}
Finder field(String key) => find.byKey(ValueKey('checkout-$key'));
String text(WidgetTester t, String key) => t.widget<TextFormField>(field(key)).controller!.text;
Future<void> open(WidgetTester tester, ProfileFake repo) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(600, 1200);
  addTearDown(tester.view.resetPhysicalSize); addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(home: CheckoutScreen(cart: cart, repository: FakeOrders(), profileRepository: repo)));
  await tester.pump();
}
void main() {
  testWidgets('saved profile fills all four delivery fields without writing profile', (tester) async {
    final repo = ProfileFake(); await open(tester, repo); await tester.pumpAndSettle();
    expect(text(tester, 'name'), 'Ayesha'); expect(text(tester, 'phone'), '03001234567');
    expect(text(tester, 'city'), 'Lahore'); expect(text(tester, 'address'), 'House 1');
    await tester.enterText(field('city'), 'Karachi'); expect(repo.saves, 0);
  });
  testWidgets('late response preserves typed and deliberately erased fields', (tester) async {
    final repo = ProfileFake()..pending = Completer<UserProfile>(); await open(tester, repo);
    await tester.enterText(field('name'), 'Custom');
    await tester.enterText(field('city'), 'Temporary'); await tester.enterText(field('city'), '');
    repo.pending!.complete(repo.profile); await tester.pumpAndSettle();
    expect(text(tester, 'name'), 'Custom'); expect(text(tester, 'city'), '');
    expect(text(tester, 'address'), 'House 1');
  });
  testWidgets('failed load permits manual input and safe retry', (tester) async {
    final repo = ProfileFake()..fail = true; await open(tester, repo); await tester.pumpAndSettle();
    await tester.enterText(field('name'), 'Manual'); repo.fail = false;
    await tester.tap(find.text('Retry profile')); await tester.pumpAndSettle();
    expect(text(tester, 'name'), 'Manual'); expect(text(tester, 'phone'), '03001234567'); expect(repo.loads, 2);
  });
  testWidgets('partial profile leaves missing fields editable', (tester) async {
    final repo = ProfileFake()..profile = UserProfile.fromMap({'name': 'Existing'});
    await open(tester, repo); await tester.pumpAndSettle();
    expect(text(tester, 'name'), 'Existing'); expect(text(tester, 'phone'), '');
    await tester.enterText(field('phone'), '03001234567'); expect(text(tester, 'phone'), '03001234567');
  });
  testWidgets('disposing during profile load is safe', (tester) async {
    final repo = ProfileFake()..pending = Completer<UserProfile>(); await open(tester, repo);
    await tester.pumpWidget(const SizedBox()); repo.pending!.complete(repo.profile); await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
