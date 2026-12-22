// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/product_photo.dart';

/// Supports merchant photos and bundled fictional demo product photography.
class ProductImage extends StatelessWidget {
  const ProductImage({super.key, required this.source, required this.label, this.productId});
  final String source;
  final String label;
  final String? productId;

  Widget _placeholder(BuildContext context, {bool loading = false}) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Center(
        child: loading
            ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(Icons.image_not_supported_outlined, color: colors.onSurfaceVariant, size: 40,
                semanticLabel: 'Image unavailable'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resolved = resolveProductImage(source, productId: productId);
    if (resolved.startsWith('assets/products/')) {
      return Image.asset(resolved, fit: BoxFit.contain, width: double.infinity,
        semanticLabel: label, errorBuilder: (context, error, stack) => _placeholder(context));
    }
    final uri = Uri.tryParse(resolved);
    if (uri == null || !uri.hasAuthority || !['https', 'http'].contains(uri.scheme)) {
      return _placeholder(context);
    }
    return Image.network(resolved, fit: BoxFit.contain, width: double.infinity,
      semanticLabel: label,
      loadingBuilder: (context, child, progress) => progress == null
          ? child : _placeholder(context, loading: true),
      errorBuilder: (context, error, stack) => _placeholder(context));
  }
}
