// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/order_history.dart';
import '../models/product.dart';

String orderDate(BuildContext context, DateTime date) {
  final local = date.toLocal();
  final material = MaterialLocalizations.of(context);
  return '${material.formatShortDate(local)} · ${material.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}

String orderStatus(String status) => status == 'placed' ? 'Placed' : status;

class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({super.key, required this.order});
  final SavedOrder order;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Order details')),
    body: SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 680),
      child: ListView(padding: const EdgeInsets.all(20), children: [
        Text('Order ID: ${order.id}', style: Theme.of(context).textTheme.titleLarge),
        Text(orderDate(context, order.createdAt)),
        Align(alignment: Alignment.centerLeft, child: Chip(label: Text(orderStatus(order.status)))),
        const Divider(),
        Text('Items (${order.itemCount})', style: Theme.of(context).textTheme.titleLarge),
        for (final item in order.items) Padding(padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.name, style: Theme.of(context).textTheme.titleMedium),
            Wrap(spacing: 16, runSpacing: 4, children: [
              Text('${item.quantity} × ${formatPkr(item.unitPricePaisa)}'),
              Text(formatPkr(item.lineTotalPaisa), style: Theme.of(context).textTheme.titleSmall),
            ]),
          ])),
        const Divider(),
        Text('Total: ${formatPkr(order.totalPaisa)}', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 24),
        Text('Delivery information', style: Theme.of(context).textTheme.titleLarge),
        Text(order.delivery.name), Text(order.delivery.phone),
        Text(order.delivery.city), Text(order.delivery.address),
      ]),
    ))),
  );
}
