import 'cart_item.dart';

/// Immutable delivery data captured at submission time.
class DeliveryDetails {
  DeliveryDetails({required String name, required String phone,
    required String city, required String address})
      : name = name.trim(), phone = phone.trim(), city = city.trim(),
        address = address.trim();

  final String name, phone, city, address;

  static String? validateName(String? value) => _required(value, 'name', 120);
  static String? validatePhone(String? value) =>
      RegExp(r'^03\d{9}$').hasMatch(value?.trim() ?? '')
          ? null : 'Enter 11 digits starting with 03';
  static String? validateCity(String? value) => _required(value, 'city', 120);
  static String? validateAddress(String? value) => _required(value, 'street address', 500);

  static String? _required(String? value, String label, int max) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Enter your $label';
    if (text.length > max) return 'Use at most $max characters';
    return null;
  }

  bool get isValid => validateName(name) == null && validatePhone(phone) == null &&
      validateCity(city) == null && validateAddress(address) == null;

  Map<String, dynamic> toMap() => {
    'name': name, 'phone': phone, 'city': city, 'address': address,
  };
}

/// A checked-out product snapshot, independent of later catalogue edits.
class OrderLine {
  const OrderLine({required this.productId, required this.name,
    required this.quantity, required this.unitPricePaisa});
  final String productId, name;
  final int quantity, unitPricePaisa;
  int get lineTotalPaisa => quantity * unitPricePaisa;

  factory OrderLine.fromCartItem(CartItem item) {
    if (!item.isAvailable || item.product!.id != item.productId ||
        item.productId.isEmpty || item.productId.contains('/') ||
        item.quantity! > 500 || item.product!.pricePaisa < 0 ||
        item.product!.pricePaisa > 100000000000) {
      throw const FormatException('Invalid order item or quantity above 500. Review your cart.');
    }
    return OrderLine(productId: item.productId, name: item.name,
      quantity: item.quantity!, unitPricePaisa: item.product!.pricePaisa);
  }

  Map<String, dynamic> toMap() => {
    'productId': productId, 'name': name, 'quantity': quantity,
    'unitPricePaisa': unitPricePaisa, 'lineTotalPaisa': lineTotalPaisa,
  };
}

class OrderDraft {
  OrderDraft({required this.delivery, required CartContents cart})
      : lines = List.unmodifiable(cart.items.map(OrderLine.fromCartItem)) {
    if (!delivery.isValid) throw const FormatException('Invalid delivery details.');
    if (lines.isEmpty || lines.length > 100 ||
        lines.map((line) => line.productId).toSet().length != lines.length) {
      throw const FormatException('Order must contain 1–100 distinct products.');
    }
  }
  final DeliveryDetails delivery;
  final List<OrderLine> lines;
  int get totalPaisa => lines.fold(0, (total, line) => total + line.lineTotalPaisa);
  int get itemCount => lines.fold(0, (total, line) => total + line.quantity);

  /// Compare a recovered receipt with this exact immutable request, ignoring
  /// the server-generated creation time. Do not confuse unrelated orders.
  bool matchesStored(Map<String, dynamic> data) {
    bool sameMap(Map<String, dynamic> expected, Object? actual) =>
        actual is Map && actual.length == expected.length &&
        expected.entries.every((entry) => actual[entry.key] == entry.value);
    final saved = data['items'];
    if (data['totalPaisa'] != totalPaisa || data['itemCount'] != itemCount ||
        data['status'] != 'placed' || !sameMap(delivery.toMap(), data['delivery']) ||
        saved is! List || saved.length != lines.length) {
      return false;
    }
    for (var i = 0; i < lines.length; i++) {
      if (!sameMap(lines[i].toMap(), saved[i])) return false;
    }
    return true;
  }

  Map<String, dynamic> toMap() => {
    'delivery': delivery.toMap(), 'items': lines.map((line) => line.toMap()).toList(),
    'totalPaisa': totalPaisa, 'itemCount': itemCount, 'status': 'placed',
  };
}

class OrderReceipt {
  const OrderReceipt({required this.id, required this.totalPaisa});
  final String id;
  final int totalPaisa;
}

/// A confirmed stale quote is not an ambiguous transaction outcome.
class CartChangedException implements Exception {
  const CartChangedException();
}
