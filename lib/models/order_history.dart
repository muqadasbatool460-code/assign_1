import 'order.dart';
import 'delivery_location.dart';

/// A read-only snapshot of a confirmed order, independent of the catalogue.
class SavedOrder {
  SavedOrder._({required this.id, required this.createdAt, required this.delivery,
    required List<OrderLine> items, required this.totalPaisa, required this.itemCount,
    required this.status, required this.hasUnusableDeliveryLocation}) : items = List.unmodifiable(items);

  final String id, status;
  final DateTime createdAt;
  final DeliveryDetails delivery;
  /// A malformed optional pin must not hide a valid text-address order.
  final bool hasUnusableDeliveryLocation;
  final List<OrderLine> items;
  final int totalPaisa, itemCount;

  factory SavedOrder.fromMap(String id, Map<String, dynamic> data, DateTime createdAt) {
    Never invalid() => throw const FormatException('Invalid saved order');
    final deliveryMap = data['delivery'];
    final rawItems = data['items'];
    final status = data['status'];
    if (id.isEmpty || deliveryMap is! Map || rawItems is! List ||
        rawItems.isEmpty || rawItems.length > 100 || status is! String || status.trim().isEmpty) {
      invalid();
    }
    String field(Map map, String key) {
      final value = map[key];
      if (value is! String) invalid();
      return value;
    }
    final pin = DeliveryLocation.tryFromMap(deliveryMap['deliveryLocation']);
    final delivery = DeliveryDetails(name: field(deliveryMap, 'name'),
      phone: field(deliveryMap, 'phone'), city: field(deliveryMap, 'city'),
      address: field(deliveryMap, 'address'), deliveryLocation: pin);
    if (!delivery.isValid) invalid();
    final items = <OrderLine>[];
    final ids = <String>{};
    for (final raw in rawItems) {
      if (raw is! Map) invalid();
      final productId = field(raw, 'productId');
      final name = field(raw, 'name');
      final quantity = raw['quantity'];
      final price = raw['unitPricePaisa'];
      if (productId.isEmpty || productId.contains('/') || !ids.add(productId) ||
          name.trim().isEmpty || quantity is! int || quantity < 1 || quantity > 500 ||
          price is! int || price < 0 || price > 100000000000) {
        invalid();
      }
      final line = OrderLine(productId: productId, name: name,
        quantity: quantity, unitPricePaisa: price);
      if (raw['lineTotalPaisa'] != line.lineTotalPaisa) invalid();
      items.add(line);
    }
    final total = items.fold<int>(0, (sum, item) => sum + item.lineTotalPaisa);
    final count = items.fold<int>(0, (sum, item) => sum + item.quantity);
    if (data['totalPaisa'] is! int || data['totalPaisa'] != total ||
        data['itemCount'] is! int || data['itemCount'] != count) {
      invalid();
    }
    return SavedOrder._(id: id, createdAt: createdAt, delivery: delivery,
      items: items, totalPaisa: total, itemCount: count, status: status,
      hasUnusableDeliveryLocation: deliveryMap.containsKey('deliveryLocation') && pin == null);
  }
}

class OrderHistory {
  OrderHistory(Iterable<SavedOrder> orders, {this.invalidCount = 0, this.fromCache = false})
      : orders = List.unmodifiable(orders.toList()..sort((a, b) {
          final byDate = b.createdAt.compareTo(a.createdAt);
          return byDate == 0 ? b.id.compareTo(a.id) : byDate;
        }));
  final List<SavedOrder> orders;
  final int invalidCount;
  final bool fromCache;
}
