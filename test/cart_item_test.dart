
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/cart_item.dart';
import 'package:shopease/models/product.dart';

const product = Product(id: 'p', name: 'Product', description: '', pricePaisa: 12345, imageUrl: '');

void main() {
  test('positive integer quantities only', () {
    expect(CartItem.parseQuantity(3), 3);
    for (final value in [null, 0, -1, 1.5, '2', true]) {
      expect(CartItem.parseQuantity(value), isNull);
    }
  });
  test('line and subtotal use integer paisa exactly', () {
    const a = CartItem(productId: 'p', quantity: 3, product: product);
    const b = CartItem(productId: 'q', quantity: 2,
      product: Product(id: 'q', name: 'Other', description: '', pricePaisa: 101, imageUrl: ''));
    final cart = CartContents([a, b]);
    expect(a.lineTotalPaisa, 37035);
    expect(cart.subtotalPaisa, 37237);
    expect(formatPkr(cart.subtotalPaisa), 'Rs 372.37');
    expect(cart.itemCount, 5);
    expect(cart.canCheckout, isTrue);
  });
  test('unavailable and malformed rows do not contribute and block checkout', () {
    const valid = CartItem(productId: 'p', quantity: 2, product: product);
    const missing = CartItem(productId: 'missing', quantity: 4, product: null);
    const malformed = CartItem(productId: 'invalid', quantity: null, product: product);
    final cart = CartContents([valid, missing, malformed]);
    expect(missing.isAvailable, isFalse);
    expect(malformed.isAvailable, isFalse);
    expect(cart.subtotalPaisa, 24690);
    expect(cart.canCheckout, isFalse);
  });
  test('empty cart cannot checkout and contents are immutable', () {
    final source = <CartItem>[];
    final cart = CartContents(source);
    source.add(const CartItem(productId: 'p', quantity: 1, product: product));
    expect(cart.items, isEmpty);
    expect(cart.subtotalPaisa, 0);
    expect(cart.itemCount, 0);
    expect(cart.canCheckout, isFalse);
    expect(() => cart.items.add(source.first), throwsUnsupportedError);
  });
}
