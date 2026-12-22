import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/product.dart';
import 'package:shopease/models/user_profile.dart';
import 'package:shopease/services/profile_service.dart';
import 'package:shopease/screens/home_screen.dart';
import 'package:shopease/screens/main_navigation_host.dart';
import 'package:shopease/screens/product_catalogue.dart';
import 'package:shopease/screens/profile_screen.dart';
import 'package:shopease/services/product_service.dart';

class NavigationProducts implements ProductRepository {
  int loads = 0;
  Completer<CatalogueResult>? pending;
  static const product = Product(id: 'p', name: 'Demo headphones',
    description: 'Demo', pricePaisa: 349900, imageUrl: '');

  @override
  Future<CatalogueResult> loadProducts() async {
    loads++;
    return pending == null ? const CatalogueResult([product]) : await pending!.future;
  }

  @override
  Future<Product?> loadProduct(String id) async => product;
}

class NavigationProfile implements ProfileRepository {
  @override
  Future<UserProfile> loadProfile() async => UserProfile.fromMap(const {});
  @override
  Future<void> saveProfile(UserProfile profile) async {}
}

final navigationProfile = NavigationProfile();

Widget app(NavigationProducts repo, {ValueNotifier<int>? controller,
    bool enabled = true}) => MaterialApp(home: Builder(builder: (context) {
  return MainNavigationHost(orders: const SizedBox(), 
    controller: controller, enabled: enabled,
    appBar: AppBar(title: const Text('ShopEase'), actions: [
      IconButton(tooltip: 'Open cart', icon: const Icon(Icons.shopping_cart_outlined),
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => Scaffold(appBar: AppBar(title: const Text('Shopping cart')))))),
    ]),
    profile: ProfileScreen(email: 'test@example.com', repository: navigationProfile),
    home: HomeScreen(profile: const Stream.empty(),
      repository: repo, onAddToCart: (_) async {}),
  );
}));

Finder tab(String label) => find.descendant(of: find.byType(NavigationBar), matching: find.text(label));
int selection(WidgetTester tester) => tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

void main() {
  testWidgets('Home default and persistent app bar with three destinations', (tester) async {
    final repo = NavigationProducts();
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();
    expect(selection(tester), 0);
    expect(find.text('Demo headphones'), findsOneWidget);
    expect(find.text('ShopEase'), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(3));
    await tester.tap(tab('Profile'));
    await tester.pumpAndSettle();
    expect(selection(tester), 1);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('ShopEase'), findsOneWidget);
    expect(find.byTooltip('Open cart'), findsOneWidget);
  });
  testWidgets('switching repeatedly retains one catalogue and one fetch', (tester) async {
    final repo = NavigationProducts();
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(tab('Profile'));
      await tester.pumpAndSettle();
      await tester.tap(tab('Home'));
      await tester.pumpAndSettle();
    }
    expect(selection(tester), 0);
    expect(find.text('Demo headphones'), findsOneWidget);
    expect(find.byType(ProductCatalogue, skipOffstage: false), findsOneWidget);
    expect(repo.loads, 1);
  });
  testWidgets('selected Profile survives portrait to landscape and back', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = NavigationProducts();
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();
    await tester.tap(tab('Profile'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(800, 400);
    await tester.pumpAndSettle();
    expect(selection(tester), 1);
    expect(find.byType(ProfileScreen), findsOneWidget);
    tester.view.physicalSize = const Size(400, 800);
    await tester.pumpAndSettle();
    expect(selection(tester), 1);
    expect(repo.loads, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets('cart route Back retains the selected Profile tab', (tester) async {
    await tester.pumpWidget(app(NavigationProducts()));
    await tester.pumpAndSettle();
    await tester.tap(tab('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open cart'));
    await tester.pumpAndSettle();
    expect(find.text('Shopping cart'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(selection(tester), 1);
  });
  testWidgets('catalogue completes while Profile selected without new fetch', (tester) async {
    final repo = NavigationProducts()..pending = Completer<CatalogueResult>();
    await tester.pumpWidget(app(repo));
    await tester.pump();
    await tester.tap(tab('Profile'));
    await tester.pump(const Duration(milliseconds: 350));
    repo.pending!.complete(const CatalogueResult([NavigationProducts.product]));
    await tester.pumpAndSettle();
    expect(selection(tester), 1);
    await tester.tap(tab('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Demo headphones'), findsOneWidget);
    expect(repo.loads, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets('external success selection returns to Home and disabled navigation is safe', (tester) async {
    final controller = ValueNotifier<int>(0);
    final repo = NavigationProducts();
    await tester.pumpWidget(app(repo, controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(tab('Profile'));
    await tester.pumpAndSettle();
    expect(controller.value, 1);
    controller.value = 0;
    await tester.pumpAndSettle();
    expect(selection(tester), 0);
    await tester.pumpWidget(app(repo, controller: controller, enabled: false));
    await tester.pumpAndSettle();
    await tester.tap(tab('Profile'));
    await tester.pumpAndSettle();
    expect(selection(tester), 0);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}
