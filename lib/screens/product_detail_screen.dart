// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/product.dart';
import '../services/product_service.dart';
import '../widgets/catalogue_message.dart';
import '../widgets/product_image.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key, required this.productId,
    required this.repository, required this.onAddToCart});
  final String productId;
  final ProductRepository repository;
  final Future<void> Function(String) onAddToCart;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late Future<Product?> _product;
  bool _adding = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _product = _load();
  }

  Future<Product?> _load() => Future<Product?>.sync(
    () => widget.repository.loadProduct(widget.productId),
  );

  @override
  void didUpdateWidget(covariant ProductDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        oldWidget.productId != widget.productId ||
        oldWidget.onAddToCart != widget.onAddToCart) {
      _generation++;
      _adding = false;
      _product = _load();
    }
  }

  void _retry() {
    if (!mounted) return;
    final next = _load();
    setState(() { _product = next; });
  }

  Future<void> _add(Product product) async {
    if (!mounted || _adding) return;
    final generation = _generation;
    setState(() => _adding = true);
    String message;
    try {
      await widget.onAddToCart(product.id);
      message = 'Added to cart';
    } catch (_) {
      message = 'Could not add to cart. Please try again.';
    }
    if (!mounted) return;
    if (generation != _generation) return;
    setState(() => _adding = false);
    if (ModalRoute.of(context)?.isCurrent != true) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Product details')),
      body: FutureBuilder<Product?>(
        future: _product,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return CatalogueMessage(message: 'Could not load product. Tap to retry.', icon: Icons.cloud_off_outlined, onRetry: _retry);
          }
          final product = snapshot.data;
          if (product == null) {
            return CatalogueMessage(message: 'This product is no longer available.', icon: Icons.inventory_2_outlined, onRetry: _retry);
          }
          return SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    ClipRRect(borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(aspectRatio: 1.35,
                        child: ProductImage(source: product.imageUrl, label: product.name, productId: product.id))),
                    const SizedBox(height: 24),
                    Text(product.name, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(formatPkr(product.pricePaisa), style: theme.textTheme.headlineSmall?.copyWith(
                      color: theme.colorScheme.primary, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 24),
                    Text('Description', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(product.description.isEmpty ? 'No description available.' : product.description,
                      style: theme.textTheme.bodyLarge),
                    const SizedBox(height: 28),
                    ElevatedButton.icon(
                      onPressed: _adding ? null : () => _add(product),
                      icon: _adding ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.add_shopping_cart),
                      label: Text(_adding ? 'Adding…' : 'Add to cart'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
