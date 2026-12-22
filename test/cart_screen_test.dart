import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/cart_item.dart';
import 'package:shopease/models/product.dart';
import 'package:shopease/models/order.dart';
import 'package:shopease/services/order_service.dart';
import 'package:shopease/screens/cart_screen.dart';
import 'package:shopease/services/cart_service.dart';

const sample = Product(id: 'p', name: 'Headphones', description: '', pricePaisa: 349900, imageUrl: '');

class FakeCart implements CartRepository {
  FakeCart({this.quantity = 2});
  int quantity;
  bool unavailable = false;
  bool failLoad = false;
  bool failWrite = false;
  int changes = 0;
  int loads = 0;
  Completer<void>? pendingWrite;
  Completer<CartContents>? pendingLoad;

  @override
  Future<CartContents> loadCart() async {
    loads++;
    if (failLoad) throw StateError('offline');
    if (pendingLoad != null) return pendingLoad!.future;
    return CartContents(quantity == 0 ? [] : [CartItem(productId: 'p', quantity: quantity,
      product: unavailable ? null : sample)]);
  }

  @override
  Future<void> addProduct(String productId) async { quantity++; }
  @override
  Future<void> changeQuantity(String productId, int delta) async {
    changes++;
    if (pendingWrite != null) await pendingWrite!.future;
    if (failWrite) throw StateError('offline');
    quantity += delta;
  }
  @override
  Future<void> removeProduct(String productId) async {
    if (failWrite) throw StateError('offline');
    quantity = 0;
  }
}

class UnusedOrderRepository implements OrderRepository {
  @override
  String newAttemptId() => throw UnimplementedError();
  @override
  Future<OrderReceipt> placeOrder(String attemptId, OrderDraft draft) => throw UnimplementedError();
}

Widget screen(FakeCart cart) => MaterialApp(home: CartScreen(
  repository: cart, orderRepository: UnusedOrderRepository()));
Finder control(String action) => find.byKey(ValueKey('$action-p'));
String? subtotal(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('cart-subtotal'))).data;

void main() {
  testWidgets('loading and saved cart subtotal', (tester) async {
    final cart = FakeCart()..pendingLoad = Completer<CartContents>();
    await tester.pumpWidget(screen(cart));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    cart.pendingLoad!.complete(CartContents([const CartItem(productId: 'p', quantity: 2, product: sample)]));
    await tester.pumpAndSettle();
    expect(find.text('Headphones'), findsOneWidget);
    expect(subtotal(tester), 'Rs 6,998');
  });
  testWidgets('increase and decrease update server-derived subtotal', (tester) async {
    final cart = FakeCart();
    await tester.pumpWidget(screen(cart));
    await tester.pumpAndSettle();
    await tester.tap(control('increase'));
    await tester.pumpAndSettle();
    expect(subtotal(tester), 'Rs 10,497');
    await tester.tap(control('decrease'));
    await tester.pumpAndSettle();
    expect(subtotal(tester), 'Rs 6,998');
    expect(cart.changes, 2);
    expect(cart.loads, 3);
  });
  testWidgets('minimum quantity one and remove shows empty state', (tester) async {
    final cart = FakeCart(quantity: 1);
    await tester.pumpWidget(screen(cart));
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(control('decrease')).onPressed, isNull);
    await tester.tap(control('remove'));
    await tester.pumpAndSettle();
    expect(find.text('Your cart is empty'), findsOneWidget);
    expect(find.text('Checkout'), findsNothing);
  });
  testWidgets('loading error offers retry', (tester) async {
    final cart = FakeCart()..failLoad = true;
    await tester.pumpWidget(screen(cart));
    await tester.pumpAndSettle();
    expect(find.text('Could not load cart. Tap to retry.'), findsOneWidget);
    cart.failLoad = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(subtotal(tester), 'Rs 6,998');
  });
  testWidgets('failed write does not change totals', (tester) async {
    final cart = FakeCart()..failWrite = true;
    await tester.pumpWidget(screen(cart));
    await tester.pumpAndSettle();
    await tester.tap(control('increase'));
    await tester.pumpAndSettle();
    expect(find.text('Could not update cart. Please try again.'), findsOneWidget);
    expect(subtotal(tester), 'Rs 6,998');
  });
  testWidgets('pending write disables further mutations and checkout', (tester) async {
    final cart = FakeCart()..pendingWrite = Completer<void>();
    await tester.pumpWidget(screen(cart));
    await tester.pumpAndSettle();
    await tester.tap(control('increase'));
    await tester.pump();
    expect(tester.widget<IconButton>(control('increase')).onPressed, isNull);
    expect(tester.widget<IconButton>(control('decrease')).onPressed, isNull);
    final checkout = find.byKey(const ValueKey('cart-checkout'));
    expect(tester.widget<ElevatedButton>(checkout).onPressed, isNull);
    cart.pendingWrite!.complete();
    await tester.pumpAndSettle();
    expect(cart.changes, 1);
    expect(subtotal(tester), 'Rs 10,497');
  });
  testWidgets('unavailable row blocks checkout but can be removed', (tester) async {
    final cart = FakeCart()..unavailable = true;
    await tester.pumpWidget(screen(cart));
    await tester.pumpAndSettle();
    expect(find.text('Unavailable product'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(find.byKey(const ValueKey('cart-checkout'))).onPressed, isNull);
    expect(tester.widget<IconButton>(control('increase')).onPressed, isNull);
    await tester.tap(control('remove'));
    await tester.pumpAndSettle();
    expect(find.text('Your cart is empty'), findsOneWidget);
  });
  testWidgets('checkout opens summary and Back reloads saved cart', (tester) async {
    final cart = FakeCart();
    await tester.pumpWidget(screen(cart));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Checkout'));
    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();
    expect(find.text('Order summary'), findsOneWidget);
    expect(find.text('Subtotal: Rs 6,998'), findsOneWidget);
    expect(find.text('Delivery information'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Place order'), 200, scrollable: find.descendant(of: find.byKey(const ValueKey('checkout-scroll')), matching: find.byType(Scrollable)).first);
    expect(find.text('Place order'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Back to cart'), 100, scrollable: find.descendant(of: find.byKey(const ValueKey('checkout-scroll')), matching: find.byType(Scrollable)).first);
    await tester.tap(find.text('Back to cart'));
    await tester.pumpAndSettle();
    expect(cart.loads, 2);
    expect(subtotal(tester), 'Rs 6,998');
  });
  testWidgets('disposing during write is safe', (tester) async {
    final cart = FakeCart()..pendingWrite = Completer<void>();
    await tester.pumpWidget(screen(cart));
    await tester.pumpAndSettle();
    await tester.tap(control('increase'));
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    cart.pendingWrite!.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
