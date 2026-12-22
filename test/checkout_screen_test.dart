import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/cart_item.dart';
import 'package:shopease/models/order.dart';
import 'package:shopease/models/product.dart';
import 'package:shopease/screens/checkout_screen.dart';
import 'package:shopease/services/order_service.dart';

class FakeOrders implements OrderRepository {
  int ids = 0;
  final attempts = <String>[];
  final drafts = <OrderDraft>[];
  bool fail = false;
  bool stale = false;
  Completer<OrderReceipt>? pending;
  @override
  String newAttemptId() => 'attempt-${++ids}';
  @override
  Future<OrderReceipt> placeOrder(String attemptId, OrderDraft draft) async {
    attempts.add(attemptId);
    drafts.add(draft);
    if (pending != null) return pending!.future;
    if (stale) throw const CartChangedException();
    if (fail) throw StateError('network');
    return OrderReceipt(id: attemptId, totalPaisa: draft.totalPaisa);
  }
}

final cart = CartContents([const CartItem(productId: 'p', quantity: 2,
  product: Product(id: 'p', name: 'Sample', description: '', pricePaisa: 12345, imageUrl: ''))]);
Finder key(String value) => find.byKey(ValueKey(value));

Future<void> open(WidgetTester tester, FakeOrders repo, {void Function(OrderReceipt?)? result}) async {
  await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(
    body: TextButton(onPressed: () async {
      final receipt = await Navigator.of(context).push<OrderReceipt>(MaterialPageRoute(
        builder: (_) => CheckoutScreen(cart: cart, repository: repo)));
      result?.call(receipt);
    }, child: const Text('Open checkout')),
  ))));
  await tester.tap(find.text('Open checkout'));
  await tester.pumpAndSettle();
}
Future<void> fill(WidgetTester tester, {String phone = '03001234567'}) async {
  for (final entry in {'checkout-name': 'Ayesha', 'checkout-phone': phone,
    'checkout-city': 'Lahore', 'checkout-address': 'House 1'}.entries) {
    await tester.scrollUntilVisible(key(entry.key), 120, scrollable: find.descendant(of: find.byKey(const ValueKey('checkout-scroll')), matching: find.byType(Scrollable)).first);
    await tester.enterText(key(entry.key), entry.value);
  }
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}
Future<void> submit(WidgetTester tester) async {
  await tester.scrollUntilVisible(key('place-order'), 150, scrollable: find.descendant(of: find.byKey(const ValueKey('checkout-scroll')), matching: find.byType(Scrollable)).first);
  await tester.tap(key('place-order'));
  await tester.pump();
}

void main() {
  testWidgets('invalid phone prevents order submission', (tester) async {
    final repo = FakeOrders();
    await open(tester, repo);
    await fill(tester, phone: '123');
    await submit(tester);
    await tester.pumpAndSettle();
    expect(repo.attempts, isEmpty);
    await tester.scrollUntilVisible(key('checkout-phone'), -120, scrollable: find.descendant(of: find.byKey(const ValueKey('checkout-scroll')), matching: find.byType(Scrollable)).first);
    expect(find.text('Enter 11 digits starting with 03'), findsOneWidget);
  });
  testWidgets('success returns confirmed receipt', (tester) async {
    final repo = FakeOrders();
    OrderReceipt? receipt;
    await open(tester, repo, result: (r) => receipt = r);
    await fill(tester);
    await submit(tester);
    await tester.pumpAndSettle();
    expect(receipt?.totalPaisa, 24690);
    expect(repo.attempts, ['attempt-1']);
    expect(find.text('Open checkout'), findsOneWidget);
  });
  testWidgets('uncertain failure retries same ID and immutable draft', (tester) async {
    final repo = FakeOrders()..fail = true;
    await open(tester, repo);
    await fill(tester);
    await submit(tester);
    await tester.pumpAndSettle();
    expect(find.text('Retry order'), findsOneWidget);
    repo.fail = false;
    await submit(tester);
    await tester.pumpAndSettle();
    expect(repo.attempts, ['attempt-1', 'attempt-1']);
    expect(identical(repo.drafts.first, repo.drafts.last), isTrue);
  });
  testWidgets('changed cart blocks repeat submission', (tester) async {
    final repo = FakeOrders()..stale = true;
    await open(tester, repo);
    await fill(tester);
    await submit(tester);
    await tester.pumpAndSettle();
    expect(tester.widget<ElevatedButton>(key('place-order')).onPressed, isNull);
    expect(repo.attempts.length, 1);
  });
  testWidgets('pending order disables submission and back', (tester) async {
    final repo = FakeOrders()..pending = Completer<OrderReceipt>();
    await open(tester, repo);
    await fill(tester);
    await submit(tester);
    expect(tester.widget<ElevatedButton>(key('place-order')).onPressed, isNull);
    expect(tester.widget<PopScope>(key('checkout-pop-scope')).canPop, isFalse);
    repo.pending!.complete(const OrderReceipt(id: 'attempt-1', totalPaisa: 24690));
    await tester.pumpAndSettle();
    expect(repo.attempts.length, 1);
  });
}
