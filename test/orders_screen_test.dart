import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/order_history.dart';
import 'package:shopease/screens/main_navigation_host.dart';
import 'package:shopease/screens/orders_screen.dart';
import 'package:shopease/screens/order_detail_screen.dart';
import 'package:shopease/services/order_history_service.dart';
import 'order_history_test.dart' show saved;

class HistoryFake implements OrderHistoryRepository {
  final events = StreamController<OrderHistory>.broadcast();
  int watches = 0;
  @override
  Stream<OrderHistory> watchOrders() { watches++; return events.stream; }
}
Widget app(HistoryFake repo, {ValueNotifier<int>? tab}) => MaterialApp(home: MainNavigationHost(
  controller: tab, appBar: AppBar(title: const Text('ShopEase')), home: const Text('Home content'),
  profile: const Text('Profile content'), orders: OrdersScreen(repository: repo)));
Finder tab(String name) => find.descendant(of: find.byType(NavigationBar), matching: find.text(name));

Future<void> open(WidgetTester tester, HistoryFake repo) async {
  await tester.pumpWidget(app(repo));
  await tester.pump();
  await tester.tap(tab('Orders'));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('third tab shows loading then empty history', (tester) async {
    final repo = HistoryFake(); addTearDown(repo.events.close);
    await open(tester, repo);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repo.events.add(OrderHistory([])); await tester.pumpAndSettle();
    expect(find.text('No orders yet.'), findsOneWidget);
  });
  testWidgets('newest first, detail uses historical amounts and Back returns', (tester) async {
    final repo = HistoryFake(); addTearDown(repo.events.close);
    await open(tester, repo);
    repo.events.add(OrderHistory([saved('older', 1), saved('newer', 2)])); await tester.pumpAndSettle();
    final newer = find.byKey(const ValueKey('order-newer'));
    final older = find.byKey(const ValueKey('order-older'));
    expect(tester.getTopLeft(newer).dy, lessThan(tester.getTopLeft(older).dy));
    await tester.tap(newer); await tester.pumpAndSettle();
    expect(find.byType(OrderDetailScreen), findsOneWidget);
    expect(find.text('Original product'), findsOneWidget);
    expect(find.text('Total: Rs 246.90'), findsOneWidget);
    expect(find.text('House 1'), findsOneWidget);
    await tester.pageBack(); await tester.pumpAndSettle();
    expect(newer, findsOneWidget);
  });
  testWidgets('stream errors allow retry and cache state is labelled', (tester) async {
    final repo = HistoryFake(); addTearDown(repo.events.close);
    await open(tester, repo);
    repo.events.addError(StateError('offline')); await tester.pumpAndSettle();
    await tester.tap(find.text('Retry orders')); await tester.pump();
    repo.events.add(OrderHistory([], fromCache: true, invalidCount: 1)); await tester.pumpAndSettle();
    expect(repo.watches, 2);
    expect(find.text('No cached orders.'), findsOneWidget);
    expect(find.text('1 order record(s) could not be read.'), findsOneWidget);
  });
  testWidgets('order placed on another tab appears without resubscribing', (tester) async {
    final repo = HistoryFake(); addTearDown(repo.events.close);
    await open(tester, repo);
    repo.events.add(OrderHistory([])); await tester.pumpAndSettle();
    await tester.tap(tab('Home')); await tester.pumpAndSettle();
    repo.events.add(OrderHistory([saved('new', 3)])); await tester.pumpAndSettle();
    await tester.tap(tab('Orders')); await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('order-new')), findsOneWidget);
    expect(repo.watches, 1);
  });
  testWidgets('repository change hides previous orders until new data', (tester) async {
    final old = HistoryFake(); final next = HistoryFake();
    addTearDown(old.events.close); addTearDown(next.events.close);
    final controller = ValueNotifier<int>(2);
    await tester.pumpWidget(app(old, tab: controller)); await tester.pump();
    old.events.add(OrderHistory([saved('old', 1)])); await tester.pumpAndSettle();
    await tester.pumpWidget(app(next, tab: controller)); await tester.pump();
    expect(find.byKey(const ValueKey('order-old')), findsNothing);
    next.events.add(OrderHistory([])); await tester.pumpAndSettle();
    expect(find.text('No orders yet.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox()); controller.dispose();
  });
}
