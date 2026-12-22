import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/delivery_address_draft.dart';
import 'package:shopease/models/delivery_location.dart';
import 'package:shopease/models/user_profile.dart';
import 'package:shopease/screens/profile_screen.dart';
import 'package:shopease/screens/manual_location_picker_screen.dart';
import 'package:shopease/services/manual_pin_selection.dart';
import 'package:shopease/services/map_provider.dart';
import 'package:shopease/services/profile_service.dart';
import 'package:shopease/theme/app_theme.dart';
import 'manual_pin_selection_test.dart' show configured, pin;
import 'map_preview_test.dart' show FakeMap, key, open, demo, tapVisible;
import 'manual_location_picker_test.dart' show ready, confirmEnabled;
import 'support/fake_device_location.dart';

final oldPin = DeliveryLocation.device(pin(30, 70), accuracyMeters: 45);
final newPin = DeliveryLocation.manual(pin(31, 73));
ManualPinSelection selection({DeliveryLocation? location}) =>
    ManualPinSelection.existingDelivery(location ?? newPin,
      address: DeliveryAddressDraft.tryCreate('New City', 'New street'));

class MemoryDeliveryProfile implements ProfileRepository {
  MemoryDeliveryProfile({DeliveryLocation? location}) {
    data.addAll(UserProfile(name: 'Demo', phone: '03001234567',
      city: 'Old City', address: 'Old street', deliveryLocation: location).toMap());
  }
  final data = <String, dynamic>{'email': 'owner@example.test', 'createdAt': 123};
  int saves = 0;
  bool fail = false;
  Completer<void>? pendingSave;
  @override
  Future<UserProfile> loadProfile() async => UserProfile.fromMap(data);
  @override
  Future<void> saveProfile(UserProfile profile) async {
    saves++;
    if (fail) throw StateError('offline');
    if (pendingSave != null) await pendingSave!.future;
    if (profile.deliveryLocation == null) data.remove('deliveryLocation');
    data.addAll(profile.toMap());
  }
}

Future<void> press(WidgetTester tester, String id, {bool settle = true}) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  await tapVisible(tester, key(id));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

String fieldValue(WidgetTester tester, String id) =>
    tester.widget<TextFormField>(key('profile-$id')).controller!.text;

void main() {
  late FakeLocationSession session;
  setUp(() => session = FakeLocationSession());
  tearDown(() async => session.close());

  Widget page(MemoryDeliveryProfile repo, {ProfileLocationPicker? picker,
    MapProviderConfig? config, Brightness brightness = Brightness.light,
    FakeLocationSession? customSession}) => MaterialApp(theme: AppTheme.build(brightness),
      home: Scaffold(body: ProfileScreen(email: 'auth@example.test', repository: repo,
        locationSession: customSession ?? session, mapConfig: config ?? configured(),
        locationPicker: picker)));

  testWidgets('private coordinate pin works without an approved map and saves only on Save', (tester) async {
    final repo = MemoryDeliveryProfile();
    await tester.pumpWidget(page(repo, config: demo()));
    await tester.pumpAndSettle();
    expect(tester.widget<OutlinedButton>(key('profile-select-location')).onPressed, isNull);
    await press(tester, 'profile-private-location');
    expect(find.text('Private delivery pin'), findsOneWidget);
    for (final entry in {'private-latitude': '31.5', 'private-longitude': '73.2'}.entries) {
      await tester.ensureVisible(key(entry.key));
      await tester.pumpAndSettle();
      await tester.enterText(key(entry.key), entry.value);
      await tester.pumpAndSettle();
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await press(tester, 'private-review');
    await press(tester, 'private-confirm');
    expect(repo.saves, 0);
    expect(find.text('Location selected. Save profile to keep it.'), findsOneWidget);
    await press(tester, 'profile-save');
    expect(repo.saves, 1);
    final saved = UserProfile.fromMap(repo.data);
    expect(saved.deliveryLocation?.coordinate.latitude, 31.5);
    expect(saved.deliveryLocation?.coordinate.longitude, 73.2);
    expect(saved.deliveryLocation?.source, 'manualPin');
  });

  testWidgets('selection updates draft only; explicit save persists location and metadata', (tester) async {
    final repo = MemoryDeliveryProfile();
    await tester.pumpWidget(page(repo, picker: (_, initial, address) async {
      expect(initial, isNull);
      expect(address?.city, 'Old City');
      return selection();
    }));
    await tester.pumpAndSettle();
    await press(tester, 'profile-select-location');
    expect(repo.saves, 0);
    expect(fieldValue(tester, 'city'), 'New City');
    expect(fieldValue(tester, 'address'), 'New street');
    expect(find.text('Selected delivery pin'), findsOneWidget);
    await press(tester, 'profile-save');
    expect(repo.saves, 1);
    expect(repo.data['email'], 'owner@example.test');
    expect(repo.data['createdAt'], 123);
    expect(UserProfile.fromMap(repo.data).deliveryLocation, newPin);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(page(repo));
    await tester.pumpAndSettle();
    expect(find.text('Saved delivery pin'), findsOneWidget);
    expect(fieldValue(tester, 'city'), 'New City');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('editing a saved pin opens with its coordinates; cancel preserves pin and text', (tester) async {
    final repo = MemoryDeliveryProfile(location: oldPin);
    await tester.pumpWidget(page(repo, picker: (_, initial, address) async {
      expect(initial, oldPin);
      expect(address?.street, 'Old street');
      return null;
    }));
    await tester.pumpAndSettle();
    await press(tester, 'profile-select-location');
    expect(fieldValue(tester, 'address'), 'Old street');
    expect(find.text('Saved delivery pin'), findsOneWidget);
    expect(repo.saves, 0);
    expect(UserProfile.fromMap(repo.data).deliveryLocation, oldPin);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('replacement clears old device accuracy and removal preserves text', (tester) async {
    final repo = MemoryDeliveryProfile(location: oldPin);
    await tester.pumpWidget(page(repo, picker: (_, _, _) async => selection()));
    await tester.pumpAndSettle();
    await press(tester, 'profile-select-location');
    await press(tester, 'profile-save');
    expect(repo.data['deliveryLocation'].containsKey('accuracyMeters'), isFalse);
    await press(tester, 'profile-remove-location');
    expect(repo.saves, 1);
    expect(repo.data.containsKey('deliveryLocation'), isTrue);
    await press(tester, 'profile-save');
    expect(repo.data.containsKey('deliveryLocation'), isFalse);
    expect(repo.data['address'], 'New street');
    expect(repo.data['city'], 'New City');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('direct city or street edit permanently invalidates draft pin', (tester) async {
    for (final id in ['city', 'address']) {
      final repo = MemoryDeliveryProfile(location: oldPin);
      await tester.pumpWidget(page(repo));
      await tester.pumpAndSettle();
      final original = fieldValue(tester, id);
      await tester.ensureVisible(key('profile-$id'));
      await tester.pump();
      await tester.enterText(key('profile-$id'), 'Changed');
      await tester.pump();
      expect(find.text('No pin selected'), findsOneWidget);
      await tester.enterText(key('profile-$id'), original);
      await tester.pump();
      expect(find.text('No pin selected'), findsOneWidget);
      await press(tester, 'profile-save');
      expect(repo.data.containsKey('deliveryLocation'), isFalse);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('legacy mismatched pin is hidden and cleared only by explicit save', (tester) async {
    final repo = MemoryDeliveryProfile(location: oldPin)..data['address'] = 'Legacy edit';
    await tester.pumpWidget(page(repo));
    await tester.pumpAndSettle();
    expect(find.text('No pin selected'), findsOneWidget);
    expect(key('profile-stale-pin'), findsOneWidget);
    expect(repo.data.containsKey('deliveryLocation'), isTrue);
    await press(tester, 'profile-save');
    expect(repo.data.containsKey('deliveryLocation'), isFalse);
    expect(repo.data['address'], 'Legacy edit');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('save failure retains confirmed draft and retry persists it', (tester) async {
    final repo = MemoryDeliveryProfile()..fail = true;
    await tester.pumpWidget(page(repo, picker: (_, _, _) async => selection()));
    await tester.pumpAndSettle();
    await press(tester, 'profile-select-location');
    await press(tester, 'profile-save');
    expect(find.text('Could not save, try again'), findsOneWidget);
    expect(find.text('Selected delivery pin'), findsOneWidget);
    expect(repo.data.containsKey('deliveryLocation'), isFalse);
    repo.fail = false;
    await press(tester, 'profile-save');
    expect(UserProfile.fromMap(repo.data).deliveryLocation, newPin);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('demo and disabled maps cannot choose or submit real pins; text save works', (tester) async {
    for (final config in [demo(), MapProviderConfig.resolve(mode: 'disabled')]) {
      final repo = MemoryDeliveryProfile();
      await tester.pumpWidget(page(repo, config: config, picker: (_, _, _) async {
        fail('Picker must not open without approved configured provider');
      }));
      await tester.pumpAndSettle();
      expect(tester.widget<OutlinedButton>(key('profile-select-location')).onPressed, isNull);
      await press(tester, 'profile-save');
      expect(repo.saves, 1);
      expect(repo.data.containsKey('deliveryLocation'), isFalse);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('late picker result cannot cross logout or account replacement', (tester) async {
    final old = MemoryDeliveryProfile(location: oldPin);
    final reply = Completer<ManualPinSelection?>();
    await tester.pumpWidget(page(old, picker: (_, _, _) => reply.future));
    await tester.pumpAndSettle();
    await press(tester, 'profile-select-location', settle: false);
    expect(tester.widget<ElevatedButton>(key('profile-save')).onPressed, isNull);
    session.end();
    await tester.pumpAndSettle();
    expect(find.text('Your session has ended. Sign in again.'), findsOneWidget);
    expect(find.text('Saved delivery pin'), findsNothing);
    final nextSession = FakeLocationSession();
    final next = MemoryDeliveryProfile();
    await tester.pumpWidget(page(next, customSession: nextSession));
    await tester.pumpAndSettle();
    reply.complete(selection());
    await tester.pumpAndSettle();
    expect(fieldValue(tester, 'city'), 'Old City');
    expect(find.text('No pin selected'), findsOneWidget);
    expect(old.saves + next.saves, 0);
    await tester.pumpWidget(const SizedBox());
    await nextSession.close();
  });

  testWidgets('a pin-only or classroom result cannot modify the profile', (tester) async {
    final repo = MemoryDeliveryProfile(location: oldPin);
    final draft = ManualPinDraft(config: demo())..setMapReady(true);
    draft.select(pin(32, 74));
    final classroom = draft.confirm()!;
    for (final result in [ManualPinSelection.existingDelivery(newPin), classroom]) {
      await tester.pumpWidget(page(repo, picker: (_, _, _) async => result));
      await tester.pumpAndSettle();
      await press(tester, 'profile-select-location');
      expect(fieldValue(tester, 'address'), 'Old street');
      expect(find.text('Saved delivery pin'), findsOneWidget);
      expect(repo.saves, 0);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('real picker route requires full reviewed address and reconfirms after pin move', (tester) async {
    final repo = MemoryDeliveryProfile();
    final map = FakeMap();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(page(repo, picker: (context, initial, address) =>
      pickDeliverySelection(context, config: configured(), initial: initial,
        initialAddress: address, session: session, surfaceBuilder: map.build,
        requireReviewedAddress: true)));
    await tester.pumpAndSettle();
    await press(tester, 'profile-select-location');
    await open(tester);
    await ready(tester, map);
    map.spec!.onPinTap!(pin(31, 73));
    await tester.pump();
    expect(confirmEnabled(tester), isFalse);
    await press(tester, 'picker-review-address');
    await tester.enterText(key('address-city'), 'New City');
    await tester.enterText(key('address-street'), 'New street');
    await press(tester, 'address-confirm');
    expect(confirmEnabled(tester), isTrue);
    map.spec!.onPinTap!(pin(32, 74));
    await tester.pump();
    expect(confirmEnabled(tester), isFalse);
    await press(tester, 'picker-review-address');
    await press(tester, 'address-confirm');
    expect(confirmEnabled(tester), isTrue);
    await press(tester, 'picker-confirm');
    expect(fieldValue(tester, 'city'), 'New City');
    expect(repo.saves, 0);
    await press(tester, 'profile-save');
    expect(UserProfile.fromMap(repo.data).deliveryLocation?.coordinate, pin(32, 74));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('dark narrow profile remains scrollable with pin and no overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = MemoryDeliveryProfile(location: oldPin);
    await tester.pumpWidget(page(repo, brightness: Brightness.dark));
    await tester.pumpAndSettle();
    await press(tester, 'profile-remove-location');
    await press(tester, 'profile-save');
    expect(repo.data.containsKey('deliveryLocation'), isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
