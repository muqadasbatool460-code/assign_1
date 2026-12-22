import 'product.dart';

/// Product data comes from the current catalogue, not from a user-writable
/// cart price. Invalid or deleted products remain removable from the cart.
class CartItem {
  const CartItem({required this.productId, required this.quantity,
    required this.product});

  final String productId;
  final int? quantity;
  final Product? product;

  static const maxQuantity = 500;

  static int? parseQuantity(Object? value) =>
      value is int && value > 0 && value <= maxQuantity ? value : null;

  bool get isAvailable => product != null && quantity != null && quantity! > 0 && quantity! <= maxQuantity;
  int get lineTotalPaisa => isAvailable ? product!.pricePaisa * quantity! : 0;
  String get name => product?.name ?? 'Unavailable product';
}

class CartContents {
  CartContents(Iterable<CartItem> items) : items = List.unmodifiable(items);
  final List<CartItem> items;

  int get itemCount => items.fold(0, (total, item) => total + (item.quantity ?? 0));
  int get subtotalPaisa => items.fold(0, (total, item) => total + item.lineTotalPaisa);
  static const maxDistinctProducts = 100;
  bool get canCheckout => items.isNotEmpty && items.length <= maxDistinctProducts &&
      items.every((item) => item.isAvailable);
}
