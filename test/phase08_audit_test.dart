// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/cart_item.dart';
import 'package:shopease/models/product.dart';
import 'package:shopease/screens/checkout_screen.dart';
import 'package:shopease/screens/order_detail_screen.dart';
import 'package:shopease/theme/app_theme.dart';
import 'package:shopease/utils/auth_validators.dart';
import 'checkout_screen_test.dart' show FakeOrders;
import 'home_integration_test.dart' show HomeRepository, addNothing;
import 'package:shopease/screens/product_catalogue.dart';
import 'order_history_test.dart' show saved;

const product = Product(id: 'p', name: 'A very long product name for a narrow screen',
  description: '', pricePaisa: 100000000000, imageUrl: '');

void main() {
  test('cart quantity limit matches checkout limit', () {
    expect(CartItem.parseQuantity(500), 500);
    expect(CartItem.parseQuantity(501), isNull);
    expect(const CartItem(productId: 'p', quantity: 501, product: product).isAvailable, isFalse);
  });
  test('distinct product count blocks oversized checkout', () {
    final items = List.generate(101, (i) => CartItem(productId: '$i', quantity: 1,
      product: Product(id: '$i', name: 'Product', description: '', pricePaisa: 100, imageUrl: '')));
    expect(CartContents(items.take(100)).canCheckout, isTrue);
    expect(CartContents(items).canCheckout, isFalse);
  });
  test('registration and profile name lengths agree', () {
    expect(AuthValidators.name(List.filled(120, 'a').join()), isNull);
    expect(AuthValidators.name(List.filled(121, 'a').join()), isNotNull);
  });
  test('brand text pairs meet WCAG AA contrast in both themes', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
    }
    for (final brightness in Brightness.values) {
      final scheme = AppTheme.build(brightness).colorScheme;
      expect(contrast(scheme.primary, scheme.onPrimary), greaterThanOrEqualTo(4.5));
      expect(contrast(scheme.primaryContainer, scheme.onPrimaryContainer), greaterThanOrEqualTo(4.5));
      expect(contrast(scheme.secondaryContainer, scheme.onSecondaryContainer), greaterThanOrEqualTo(4.5));
    }
  });
  for (final brightness in Brightness.values) {
    testWidgets('narrow checkout and details at large text: $brightness', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Widget app(Widget screen) => MaterialApp(theme: AppTheme.build(brightness),
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(2)), child: child!), home: screen);
      await tester.pumpWidget(app(CheckoutScreen(cart: CartContents(const [
        CartItem(productId: 'p', quantity: 500, product: product),
      ]), repository: FakeOrders())));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(app(OrderDetailScreen(order: saved('id', 1))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('compact catalogue keeps refresh accessible and grid scrollable', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(640, 230);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ProductCatalogue(
      repository: HomeRepository(), onAddToCart: addNothing))));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Refresh products'), findsOneWidget);
    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
