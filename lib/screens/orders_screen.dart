// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/order_history.dart';
import '../models/product.dart';
import '../services/order_history_service.dart';
import '../services/device_location_platform.dart';
import '../widgets/order_session_guard.dart';
import 'order_detail_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.repository, this.locationSession});
  final OrderHistoryRepository repository;
  final LocationSession? locationSession;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  late Stream<OrderHistory> _orders;
  bool _opening = false;

  // Convert synchronous repository failures to stream errors as well.
  Stream<OrderHistory> _watch() => _watchRepository(widget.repository);

  Stream<OrderHistory> _watchRepository(OrderHistoryRepository repository) async* {
    yield* repository.watchOrders();
  }

  @override
  void initState() { super.initState(); _orders = _watch(); }

  @override
  void didUpdateWidget(covariant OrdersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository) _orders = _watch();
  }

  void _retry() {
    final next = _watch();
    setState(() { _orders = next; });
  }

  Future<void> _open(SavedOrder order, bool Function() isActive) async {
    if (_opening || !isActive() || ModalRoute.of(context)?.isCurrent != true) return;
    final session = widget.locationSession;
    _opening = true;
    try {
      await Navigator.of(context).push<void>(MaterialPageRoute<void>(
        builder: (_) => OrderDetailScreen(order: order,
          locationSession: session)));
    } finally { _opening = false; }
  }

  @override
  Widget build(BuildContext context) => OrderSessionGuard(
    session: widget.locationSession,
    builder: (context, isActive) => StreamBuilder<OrderHistory>(
    stream: _orders, builder: (context, snapshot) {
      // StreamBuilder retains old data when changing streams. Never display it
      // until the new subscription has emitted a result.
      if (snapshot.connectionState == ConnectionState.waiting ||
          snapshot.connectionState == ConnectionState.none) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError || !snapshot.hasData) {
        return Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            const Text('Could not load orders. Check your connection and retry.'),
            TextButton(onPressed: _retry, child: const Text('Retry orders')),
          ])));
      }
      final history = snapshot.data!;
      return Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 800),
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 8, 4), child: Row(children: [
            Expanded(child: Text('My Orders', style: Theme.of(context).textTheme.headlineSmall)),
            IconButton(tooltip: 'Refresh orders', onPressed: _retry, icon: const Icon(Icons.refresh)),
          ]))),
          if (history.fromCache) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(8),
            child: Text('Showing cached orders. Connect to the internet for current history.'))),
          if (history.invalidCount > 0) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(8),
            child: Text('${history.invalidCount} order record(s) could not be read.'))),
          if (history.orders.isEmpty) SliverFillRemaining(hasScrollBody: false,
            child: Center(child: Text(history.fromCache ? 'No cached orders.' : 'No orders yet.')))
          else SliverPadding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
            sliver: SliverList(delegate: SliverChildBuilderDelegate((context, index) {
              final order = history.orders[index];
              return Card(key: ValueKey('order-${order.id}'), child: ListTile(
                title: Text('Order #${order.id}', maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text('${orderDate(context, order.createdAt)}\n${order.itemCount} item(s) · ${orderStatus(order.status)}\n${formatPkr(order.totalPaisa)}'),
                isThreeLine: true, trailing: const Icon(Icons.chevron_right), onTap: () => _open(order, isActive),
              ));
            }, childCount: history.orders.length))),
        ]),
      ));
    },
  ));
}
