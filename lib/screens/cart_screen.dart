import 'dart:async';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/cart_item.dart';
import '../models/product.dart';
import '../models/order.dart';
import '../services/order_service.dart';
import '../services/profile_service.dart';
import '../services/cart_service.dart';
import '../services/device_location_platform.dart';
import '../widgets/catalogue_message.dart';
import '../widgets/product_image.dart';
import 'checkout_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key, required this.repository, required this.orderRepository, this.onOrderPlaced, this.profileRepository, this.locationSession});
  final CartRepository repository;
  final OrderRepository orderRepository;
  final VoidCallback? onOrderPlaced;
  final ProfileRepository? profileRepository;
  final LocationSession? locationSession;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late Future<CartContents> _cart;
  bool _busy = false;
  bool _openingCheckout = false;
  bool _sessionEnded = false;
  StreamSubscription<bool>? _sessionChanges;
  bool get _sessionCurrent => !_sessionEnded && (widget.locationSession?.isCurrent ?? true);

  void _endSession() {
    if (!mounted || _sessionEnded) return;
    setState(() {
      _sessionEnded = true;
      _cart = Future.value(CartContents([]));
      _busy = false;
    });
  }

  @override
  void initState() {
    super.initState();
    final session = widget.locationSession;
    _sessionEnded = session != null && !session.isCurrent;
    _sessionChanges = session?.changes.listen((current) {
      if (!current) _endSession();
    }, onError: (Object _) => _endSession());
    _cart = _sessionCurrent ? _load() : Future.value(CartContents([]));
  }

  @override
  void didUpdateWidget(covariant CartScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.locationSession, widget.locationSession) ||
        !identical(oldWidget.repository, widget.repository) ||
        !identical(oldWidget.orderRepository, widget.orderRepository) ||
        !identical(oldWidget.profileRepository, widget.profileRepository)) {
      _endSession();
    }
  }

  @override
  void dispose() {
    final changes = _sessionChanges;
    if (changes != null) unawaited(changes.cancel().catchError((Object _) {}));
    super.dispose();
  }

  Future<CartContents> _load() => Future<CartContents>.sync(() => widget.repository.loadCart());

  void _refresh() {
    if (_busy || !_sessionCurrent) return;
    final next = _load();
    setState(() { _cart = next; });
  }

  Future<void> _mutate(Future<void> Function() action, String success) async {
    if (_busy || !_sessionCurrent) return;
    setState(() => _busy = true);
    String message;
    try {
      await action();
      message = success;
    } catch (_) {
      message = 'Could not update cart. Please try again.';
    }
    if (!mounted || !_sessionCurrent) return;
    // Reload authoritative quantities and product prices after either result.
    setState(() {
      _busy = false;
      _cart = _load();
    });
    if (ModalRoute.of(context)?.isCurrent == true) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _checkout(CartContents cart) async {
    if (!_sessionCurrent || _busy || _openingCheckout || !cart.canCheckout) return;
    _openingCheckout = true;
    var completed = false;
    try {
      final orderRepository = widget.orderRepository;
      final profileRepository = widget.profileRepository;
      final session = widget.locationSession;
      final receipt = await Navigator.of(context).push<OrderReceipt>(MaterialPageRoute(
        builder: (_) => CheckoutScreen(cart: cart, repository: orderRepository,
          profileRepository: profileRepository, locationSession: session),
      ));
      if (receipt != null && mounted && ModalRoute.of(context)?.isCurrent == true && _sessionCurrent) {
        completed = true;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          duration: const Duration(seconds: 8),
          content: Text('Order placed! ID: ${receipt.id}\nTotal: ${formatPkr(receipt.totalPaisa)}'),
        ));
        widget.onOrderPlaced?.call();
        Navigator.of(context).pop();
        return;
      }
    } finally {
      _openingCheckout = false;
      if (mounted && !completed && _sessionCurrent) _refresh();
    }
  }

  Widget _row(CartItem item) {
    final product = item.product;
    final theme = Theme.of(context);
    return Card(
      key: ValueKey('cart-${item.productId}'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(
                width: 76, height: 76,
                child: ProductImage(source: product?.imageUrl ?? '', label: item.name, productId: item.productId),
              )),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                if (item.isAvailable) ...[
                  const SizedBox(height: 4),
                  Text('${formatPkr(product!.pricePaisa)} each'),
                  Text(formatPkr(item.lineTotalPaisa), style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary, fontWeight: FontWeight.bold)),
                ] else ...[
                  Text(item.productId, maxLines: 2, overflow: TextOverflow.ellipsis),
                  Text('Unavailable or invalid item. Remove it before checkout.',
                    style: TextStyle(color: theme.colorScheme.error)),
                ],
              ])),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              IconButton(
                key: ValueKey('decrease-${item.productId}'),
                tooltip: 'Decrease quantity',
                onPressed: _busy || !item.isAvailable || item.quantity! <= 1 ? null :
                    () => _mutate(() => widget.repository.changeQuantity(item.productId, -1), 'Quantity updated'),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Semantics(label: 'Quantity', child: Text('${item.quantity ?? '—'}',
                key: ValueKey('quantity-${item.productId}'), style: theme.textTheme.titleMedium)),
              IconButton(
                key: ValueKey('increase-${item.productId}'),
                tooltip: 'Increase quantity',
                onPressed: _busy || !item.isAvailable || item.quantity! >= CartItem.maxQuantity ? null :
                    () => _mutate(() => widget.repository.changeQuantity(item.productId, 1), 'Quantity updated'),
                icon: const Icon(Icons.add_circle_outline),
              ),
              TextButton.icon(
                key: ValueKey('remove-${item.productId}'),
                onPressed: _busy ? null :
                    () => _mutate(() => widget.repository.removeProduct(item.productId), 'Item removed'),
                icon: const Icon(Icons.delete_outline), label: const Text('Remove'),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Shopping cart'), actions: [
      IconButton(onPressed: _busy || !_sessionCurrent ? null : _refresh, tooltip: 'Refresh cart', icon: const Icon(Icons.refresh)),
    ]),
    body: SafeArea(child: !_sessionCurrent
        ? const Center(child: Padding(padding: EdgeInsets.all(24),
            child: Text('Your session has ended. Sign in again.')))
        : FutureBuilder<CartContents>(
      future: _cart,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return CatalogueMessage(message: 'Could not load cart. Tap to retry.',
            icon: Icons.cloud_off_outlined, onRetry: _refresh);
        }
        final cart = snapshot.data!;
        if (cart.items.isEmpty) {
          return Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(
            mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.shopping_cart_outlined, size: 64, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16), const Text('Your cart is empty'),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Continue shopping')),
            ],
          )));
        }
        return Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_busy) const LinearProgressIndicator(),
            Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('${cart.itemCount} items',
              style: Theme.of(context).textTheme.titleMedium)),
            ...cart.items.map(_row),
            Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Subtotal', style: Theme.of(context).textTheme.titleMedium),
                Text(formatPkr(cart.subtotalPaisa), key: const ValueKey('cart-subtotal'),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                if (!cart.canCheckout) Padding(padding: const EdgeInsets.only(top: 8),
                  child: Text(cart.items.length > CartContents.maxDistinctProducts
                    ? 'Orders can contain at most 100 distinct products. Remove some items.'
                    : 'Subtotal excludes unavailable items. Remove them to continue.')),
                const SizedBox(height: 12),
                ElevatedButton.icon(key: const ValueKey('cart-checkout'),
                  onPressed: _busy || !cart.canCheckout ? null : () => _checkout(cart),
                  icon: const Icon(Icons.shopping_bag_outlined), label: const Text('Checkout')),
              ],
            ))),
          ],
        )));
      },
    )),
  );
}
