// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Supports real network product photos and the bundled demo illustrations.
class ProductImage extends StatelessWidget {
  const ProductImage({super.key, required this.source, required this.label});
  final String source;
  final String label;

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
    if (source.startsWith('assets/products/')) {
      return Image.asset(source, fit: BoxFit.contain, width: double.infinity,
        semanticLabel: label, errorBuilder: (context, error, stack) => _placeholder(context));
    }
    final uri = Uri.tryParse(source);
    if (uri == null || !uri.hasAuthority || !['https', 'http'].contains(uri.scheme)) {
      return _placeholder(context);
    }
    return Image.network(source, fit: BoxFit.contain, width: double.infinity,
      semanticLabel: label,
      loadingBuilder: (context, child, progress) => progress == null
          ? child : _placeholder(context, loading: true),
      errorBuilder: (context, error, stack) => _placeholder(context));
  }
}
