import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/product.dart';
import 'package:shopease/models/product_photo.dart';
import 'package:shopease/screens/product_catalogue.dart';
import 'package:shopease/screens/product_detail_screen.dart';
import 'package:shopease/services/product_service.dart';

const sample = Product(id: 'headphones', name: 'Wireless Headphones', description: 'Padded ear cups', pricePaisa: 349900, imageUrl: '');
const another = Product(id: 'watch', name: 'Smart Watch', description: 'Adjustable strap', pricePaisa: 599900, imageUrl: '');

class FakeRepository implements ProductRepository {
  FakeRepository({this.result = const CatalogueResult([sample, another])});
  CatalogueResult result;
  bool fail = false;
  bool invalidCatalogue = false;
  bool detailFail = false;
  bool missing = false;
  Completer<CatalogueResult>? pending;
  String? requestedId;
  int catalogueCalls = 0;

  @override
  Future<CatalogueResult> loadProducts() async {
    catalogueCalls++;
    if (fail) throw StateError('offline');
    if (invalidCatalogue) {
      throw const FormatException('No valid products in the catalogue.');
    }
    if (pending != null) return pending!.future;
    return result;
  }
  @override
  Future<Product?> loadProduct(String id) async {
    requestedId = id;
    if (detailFail) throw StateError('offline');
    return missing ? null : sample;
  }
}

Widget catalogue(FakeRepository repo, {Future<void> Function(String)? add}) => MaterialApp(
  home: Scaffold(body: ProductCatalogue(repository: repo, onAddToCart: add ?? (_) async {})),
);
Widget detail(FakeRepository repo, {Future<void> Function(String)? add}) => MaterialApp(
  home: ProductDetailScreen(productId: sample.id, repository: repo, onAddToCart: add ?? (_) async {}),
);

void main() {
  testWidgets('loading, two-column catalogue and product images fallback', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = FakeRepository()..pending = Completer<CatalogueResult>();
    await tester.pumpWidget(catalogue(repo));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repo.pending!.complete(repo.result);
    await tester.pumpAndSettle();
    expect(find.text('Wireless Headphones'), findsOneWidget);
    expect(find.text('Rs 3,499'), findsOneWidget);
    expect(find.text('Smart Watch'), findsOneWidget);
    expect(find.byIcon(Icons.image_not_supported_outlined), findsNWidgets(2));
    final grid = tester.widget<GridView>(find.byType(GridView));
    expect((grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount).crossAxisCount, 2);
  });
  test('responsive breakpoints and accessible large text', () {
    expect(catalogueColumnCount(280, 1), 1);
    expect(catalogueColumnCount(390, 1), 2);
    expect(catalogueColumnCount(800, 1), 3);
    expect(catalogueColumnCount(1200, 1), 4);
    expect(catalogueColumnCount(1200, 2), 1);
  });
  testWidgets('desktop catalogue uses four columns and shows product labels', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final products = List.generate(15, (index) => Product(id: 'p$index',
      name: 'Product $index', description: '', pricePaisa: 10000, imageUrl: ''));
    final repo = FakeRepository(result: CatalogueResult(products));
    await tester.pumpWidget(catalogue(repo));
    await tester.pumpAndSettle();
    final grid = tester.widget<GridView>(find.byType(GridView));
    final delegate = grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 4);
    expect(delegate.mainAxisExtent, lessThan(330));
    expect(find.text('Product 3').hitTestable(), findsOneWidget);
    expect(find.text('15 products'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final last = find.text('Product 14');
    await tester.scrollUntilVisible(last, 250,
      scrollable: find.descendant(of: find.byType(GridView), matching: find.byType(Scrollable)));
    // scrollUntilVisible ends with ensureVisible: its final scroll offset
    // needs a layout frame before the target is actually hit-testable.
    await tester.pumpAndSettle();
    expect(last.hitTestable(), findsOneWidget);
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(repo.requestedId, 'p14');
    expect(find.text('Product details'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test('existing demo variants receive distinct bundled photographs', () {
    expect(resolveProductImage('assets/products/headphones.png', productId: 'shopease-demo-studio-headphones'),
      'assets/products/photo-studio-headphones.jpg');
    expect(resolveProductImage('assets/products/headphones.png', productId: 'headphones'),
      'assets/products/photo-wireless-headphones.jpg');
    expect(resolveProductImage('https://merchant.example/photo.png', productId: 'shopease-demo-studio-headphones'),
      'https://merchant.example/photo.png');
    expect(resolveProductImage(''), '');
  });
  testWidgets('empty catalogue and retry', (tester) async {
    final repo = FakeRepository(result: const CatalogueResult([]));
    await tester.pumpWidget(catalogue(repo));
    await tester.pumpAndSettle();
    expect(find.text('No products yet.'), findsOneWidget);
    repo.result = const CatalogueResult([sample]);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Wireless Headphones'), findsOneWidget);
    expect(repo.catalogueCalls, 2);
  });
  testWidgets('network failure offers working retry', (tester) async {
    final repo = FakeRepository()..fail = true;
    await tester.pumpWidget(catalogue(repo));
    await tester.pumpAndSettle();
    expect(find.text('Could not load products. Tap to retry.'), findsOneWidget);
    repo.fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Smart Watch'), findsOneWidget);
  });
  testWidgets('invalid catalogue data has a distinct recoverable message', (tester) async {
    final repo = FakeRepository()..invalidCatalogue = true;
    await tester.pumpWidget(catalogue(repo));
    await tester.pumpAndSettle();
    expect(find.text('No valid products found. Check the catalogue data and retry.'), findsOneWidget);
    repo.invalidCatalogue = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Smart Watch'), findsOneWidget);
    expect(repo.catalogueCalls, 2);
  });
  testWidgets('product tap passes document ID and Back preserves catalogue', (tester) async {
    final repo = FakeRepository();
    await tester.pumpWidget(catalogue(repo));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wireless Headphones'));
    await tester.pumpAndSettle();
    expect(repo.requestedId, sample.id);
    expect(find.text('Product details'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Padded ear cups'), 160, scrollable: find.byType(Scrollable));
    expect(find.text('Padded ear cups'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Smart Watch'), findsOneWidget);
    expect(repo.catalogueCalls, 1);
  });
  testWidgets('missing product is safe and can retry', (tester) async {
    final repo = FakeRepository()..missing = true;
    await tester.pumpWidget(detail(repo));
    await tester.pumpAndSettle();
    expect(find.text('This product is no longer available.'), findsOneWidget);
    expect(find.text('Add to cart'), findsNothing);
    repo.missing = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Wireless Headphones'), findsOneWidget);
  });
  testWidgets('add to cart waits for result and blocks repeat taps', (tester) async {
    final pending = Completer<void>();
    final added = <String>[];
    await tester.pumpWidget(detail(FakeRepository(), add: (id) {
      added.add(id);
      return pending.future;
    }));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Add to cart'), 160, scrollable: find.byType(Scrollable));
    await tester.tap(find.text('Add to cart'));
    await tester.pump();
    expect(find.text('Adding…'), findsOneWidget);
    final button = tester.widget<ElevatedButton>(find.byWidgetPredicate((widget) => widget is ElevatedButton));
    expect(button.onPressed, isNull);
    expect(added, [sample.id]);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Added to cart'), findsOneWidget);
  });
  testWidgets('failed cart write reports failure and re-enables button', (tester) async {
    await tester.pumpWidget(detail(FakeRepository(), add: (_) async { throw StateError('offline'); }));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Add to cart'), 160, scrollable: find.byType(Scrollable));
    await tester.tap(find.text('Add to cart'));
    await tester.pumpAndSettle();
    expect(find.text('Could not add to cart. Please try again.'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(find.byWidgetPredicate((widget) => widget is ElevatedButton)).onPressed, isNotNull);
  });
  testWidgets('leaving catalogue during a pending request is safe', (tester) async {
    final repo = FakeRepository()..pending = Completer<CatalogueResult>();
    await tester.pumpWidget(catalogue(repo));
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('Other screen'))));
    repo.pending!.complete(repo.result);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Other screen'), findsOneWidget);
  });
}
