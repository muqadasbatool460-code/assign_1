import 'dart:math' as math;
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/product_service.dart';
import '../widgets/catalogue_message.dart';
import '../widgets/product_card.dart';
import 'product_detail_screen.dart';

/// Responsive breakpoints use logical width, not physical pixels or platform.
int catalogueColumnCount(double width, double textScale) {
  if (width < 300 || textScale > 1.7) return 1;
  if (width < 720) return 2;
  if (width < 1050) return 3;
  return 4;
}

/// Reusable catalogue owned by Home. FutureBuilder ignores completion of
/// superseded requests and unsubscribes when the widget is disposed.
class ProductCatalogue extends StatefulWidget {
  const ProductCatalogue({super.key, required this.repository, required this.onAddToCart});
  final ProductRepository repository;
  final Future<void> Function(String) onAddToCart;

  @override
  State<ProductCatalogue> createState() => _ProductCatalogueState();
}

class _ProductCatalogueState extends State<ProductCatalogue> {
  late Future<CatalogueResult> _catalogue;
  bool _openingDetails = false;

  @override
  void initState() {
    super.initState();
    _catalogue = _load();
  }

  // Capture synchronous repository failures as well as asynchronous ones.
  Future<CatalogueResult> _load() =>
      Future<CatalogueResult>.sync(widget.repository.loadProducts);

  @override
  void didUpdateWidget(covariant ProductCatalogue oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository) _catalogue = _load();
  }

  void _retry() {
    if (!mounted) return;
    final next = _load();
    setState(() { _catalogue = next; });
  }

  Future<void> _openProduct(String productId) async {
    if (!mounted || _openingDetails || ModalRoute.of(context)?.isCurrent != true) return;
    _openingDetails = true;
    // Capture the dependencies for this route before it is built.
    final repository = widget.repository;
    final addToCart = widget.onAddToCart;
    try {
      await Navigator.of(context).push<void>(MaterialPageRoute<void>(
        builder: (_) => ProductDetailScreen(
          productId: productId, repository: repository, onAddToCart: addToCart,
        ),
      ));
    } finally {
      _openingDetails = false;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<CatalogueResult>(
    future: _catalogue,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError || !snapshot.hasData) {
        final error = snapshot.error;
        final invalidCatalogue = error is FormatException &&
            error.message == 'No valid products in the catalogue.';
        return CatalogueMessage(
          message: invalidCatalogue
              ? 'No valid products found. Check the catalogue data and retry.'
              : 'Could not load products. Tap to retry.',
          icon: invalidCatalogue ? Icons.inventory_2_outlined : Icons.cloud_off_outlined,
          onRetry: _retry,
        );
      }
      final result = snapshot.data!;
      if (result.products.isEmpty) {
        return CatalogueMessage(message: 'No products yet.', icon: Icons.inventory_2_outlined, onRetry: _retry);
      }
      return LayoutBuilder(builder: (context, available) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final compact = available.maxHeight < 240 || textScale > 1.7;
        final columns = catalogueColumnCount(available.maxWidth, textScale);
        final width = (available.maxWidth - 32 - (columns - 1) * 12) / columns;
        final delegate = SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns, crossAxisSpacing: 12, mainAxisSpacing: 12,
          mainAxisExtent: math.min(width * 0.8, 172.0) + 144.0 * math.max(1.0, textScale),
        );
        Widget card(BuildContext context, int index) {
          final product = result.products[index];
          return ProductCard(key: ValueKey(product.id), product: product,
            onTap: () => _openProduct(product.id));
        }
        final header = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 4, 8, 4), child: Row(children: [
            Expanded(child: Text('${result.products.length} products', style: Theme.of(context).textTheme.titleMedium)),
            IconButton(onPressed: _retry, tooltip: 'Refresh products', icon: const Icon(Icons.refresh)),
          ])),
          if (result.skipped > 0)
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text('${result.skipped} unavailable catalogue entries were skipped.')),
        ]);
        // Short/large-text viewports scroll the header with the grid; the
        // refresh and catalogue warnings are never hidden.
        if (compact) {
          return CustomScrollView(slivers: [
          SliverToBoxAdapter(child: header),
          SliverPadding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            sliver: SliverGrid(delegate: SliverChildBuilderDelegate(card,
              childCount: result.products.length), gridDelegate: delegate)),
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          header,
          Expanded(child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), gridDelegate: delegate,
            itemCount: result.products.length, itemBuilder: card,
          )),
        ]);
      });
    },
  );
}
