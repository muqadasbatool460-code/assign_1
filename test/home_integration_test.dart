import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/product.dart';
import 'package:shopease/screens/home_screen.dart';
import 'package:shopease/screens/main_navigation_host.dart';
import 'package:shopease/screens/product_detail_screen.dart';
import 'package:shopease/services/product_service.dart';
import 'package:shopease/widgets/product_card.dart';

const first = Product(id: 'first', name: 'First product', description: 'First description', pricePaisa: 10000, imageUrl: '');
const second = Product(id: 'second', name: 'Second product', description: 'Second description', pricePaisa: 20000, imageUrl: '');
Future<void> addNothing(String id) async {}

class HomeRepository implements ProductRepository {
  CatalogueResult result = const CatalogueResult([first, second]);
  Completer<CatalogueResult>? pending;
  Completer<Product?>? pendingDetail;
  bool syncFailure = false;
  bool syncDetailFailure = false;
  int loads = 0;
  final detailIds = <String>[];

  @override
  Future<CatalogueResult> loadProducts() {
    loads++;
    if (syncFailure) throw StateError('offline');
    return pending?.future ?? Future.value(result);
  }

  @override
  Future<Product?> loadProduct(String id) {
    detailIds.add(id);
    if (syncDetailFailure) throw StateError('offline');
    return pendingDetail?.future ?? Future.value(id == first.id ? first : second);
  }
}

Widget homeApp(HomeRepository repo) => MaterialApp(home: MainNavigationHost(orders: const SizedBox(), 
  appBar: AppBar(title: const Text('ShopEase')),
  profile: const Center(child: Text('Profile page')),
  home: HomeScreen(profile: const Stream.empty(), repository: repo, onAddToCart: addNothing),
));

Finder tab(String label) => find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

void main() {
  testWidgets('Home owns catalogue and passes selected product ID; Back retains load', (tester) async {
    final repo = HomeRepository();
    await tester.pumpWidget(homeApp(repo));
    await tester.pumpAndSettle();
    expect(find.text('Hi!'), findsOneWidget);
    await tester.tap(find.text('Second product'));
    await tester.pumpAndSettle();
    expect(repo.detailIds, ['second']);
    expect(find.text('Product details'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Second product'), findsOneWidget);
    expect(repo.loads, 1);
  });

  testWidgets('rapid product activation pushes only one detail route', (tester) async {
    final repo = HomeRepository();
    await tester.pumpWidget(homeApp(repo));
    await tester.pumpAndSettle();
    final card = tester.widget<ProductCard>(find.byKey(const ValueKey('first')));
    card.onTap();
    card.onTap();
    await tester.pumpAndSettle();
    expect(repo.detailIds, ['first']);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailScreen), findsNothing);
    await tester.tap(find.text('Second product'));
    await tester.pumpAndSettle();
    expect(repo.detailIds, ['first', 'second']);
  });

  testWidgets('failure while Profile is visible can be retried from Home', (tester) async {
    final repo = HomeRepository()..pending = Completer<CatalogueResult>();
    await tester.pumpWidget(homeApp(repo));
    await tester.tap(tab('Profile'));
    await tester.pump(const Duration(milliseconds: 400));
    repo.pending!.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    await tester.tap(tab('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load products. Tap to retry.'), findsOneWidget);
    repo.pending = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('First product'), findsOneWidget);
    expect(repo.loads, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('synchronous repository failure is a retryable error', (tester) async {
    final repo = HomeRepository()..syncFailure = true;
    await tester.pumpWidget(homeApp(repo));
    await tester.pumpAndSettle();
    expect(find.text('Could not load products. Tap to retry.'), findsOneWidget);
    repo.syncFailure = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('First product'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('repository replacement ignores a superseded pending catalogue', (tester) async {
    final old = HomeRepository()..pending = Completer<CatalogueResult>();
    final fresh = HomeRepository()..result = const CatalogueResult([second]);
    await tester.pumpWidget(homeApp(old));
    await tester.pumpWidget(homeApp(fresh));
    await tester.pumpAndSettle();
    expect(find.text('Second product'), findsOneWidget);
    old.pending!.complete(const CatalogueResult([first]));
    await tester.pumpAndSettle();
    expect(find.text('First product'), findsNothing);
    expect(find.text('Second product'), findsOneWidget);
    expect(fresh.loads, 1);
  });

  testWidgets('disposing Home while Firestore-like request fails is safe', (tester) async {
    final repo = HomeRepository()..pending = Completer<CatalogueResult>();
    await tester.pumpWidget(homeApp(repo));
    await tester.pumpWidget(const MaterialApp(home: Text('Other screen')));
    repo.pending!.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Other screen'), findsOneWidget);
  });

  testWidgets('scroll position survives Home/Profile switches without refetch', (tester) async {
    final repo = HomeRepository()..result = CatalogueResult(List.generate(24, (i) => Product(
      id: 'p$i', name: 'Product $i', description: '', pricePaisa: 10000, imageUrl: '',
    )));
    await tester.pumpWidget(homeApp(repo));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(GridView), const Offset(0, -500));
    await tester.pumpAndSettle();
    double offset() => tester.state<ScrollableState>(find.descendant(
      of: find.byType(GridView), matching: find.byType(Scrollable))).position.pixels;
    final before = offset();
    expect(before, greaterThan(0));
    await tester.tap(tab('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(tab('Home'));
    await tester.pumpAndSettle();
    expect(offset(), closeTo(before, 1));
    expect(repo.loads, 1);
  });

  testWidgets('detail synchronous failure retries and preserves selected ID', (tester) async {
    final repo = HomeRepository()..syncDetailFailure = true;
    await tester.pumpWidget(homeApp(repo));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Second product'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load product. Tap to retry.'), findsOneWidget);
    repo.syncDetailFailure = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Second product'), findsOneWidget);
    expect(repo.detailIds, ['second', 'second']);
  });

  testWidgets('detail identity replacement ignores old response', (tester) async {
    final old = HomeRepository()..pendingDetail = Completer<Product?>();
    final fresh = HomeRepository();
    Widget app(HomeRepository repo, String id) => MaterialApp(home: ProductDetailScreen(
      productId: id, repository: repo, onAddToCart: addNothing,
    ));
    await tester.pumpWidget(app(old, 'first'));
    await tester.pumpWidget(app(fresh, 'second'));
    await tester.pumpAndSettle();
    old.pendingDetail!.complete(first);
    await tester.pumpAndSettle();
    expect(find.text('Second product'), findsOneWidget);
    expect(find.text('First product'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
