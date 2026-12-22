import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/cart_item.dart';
import 'package:shopease/models/order.dart';
import 'package:shopease/models/product.dart';

const product = Product(id: 'p', name: 'Sample', description: '', pricePaisa: 12345, imageUrl: '');
DeliveryDetails delivery() => DeliveryDetails(name: ' Ayesha ', phone: '03001234567', city: ' Lahore ', address: ' House 1 ');
CartItem item({int? qty = 2, Product? value = product}) => CartItem(productId: 'p', quantity: qty, product: value);

void main() {
  test('delivery trims whitespace and validates Pakistani phone', () {
    final d = delivery();
    expect(d.isValid, isTrue);
    expect(d.name, 'Ayesha');
    expect(d.city, 'Lahore');
    for (final phone in ['', '03123', '04001234567', '0300123456a', '+923001234567']) {
      expect(DeliveryDetails.validatePhone(phone), isNotNull);
    }
    expect(DeliveryDetails.validateCity('  '), isNotNull);
    expect(DeliveryDetails.validateAddress(''), isNotNull);
    expect(DeliveryDetails.validateName(''), isNotNull);
  });
  test('order captures exact integer totals and independent line data', () {
    final draft = OrderDraft(delivery: delivery(), cart: CartContents([item()]));
    expect(draft.totalPaisa, 24690);
    expect(draft.itemCount, 2);
    expect(draft.toMap()['status'], 'placed');
    expect(draft.lines.single.toMap(), {'productId': 'p', 'name': 'Sample', 'quantity': 2,
      'unitPricePaisa': 12345, 'lineTotalPaisa': 24690});
    expect(() => draft.lines.clear(), throwsUnsupportedError);
  });
  test('empty, malformed, unavailable and duplicate items are rejected', () {
    for (final items in <List<CartItem>>[[], [item(qty: null)], [item(value: null)],
      [item(), item()], [item(qty: 501)]]) {
      expect(() => OrderDraft(delivery: delivery(), cart: CartContents(items)), throwsFormatException);
    }
  });
  test('stored receipt must match the entire original draft', () {
    final draft = OrderDraft(delivery: delivery(), cart: CartContents([item()]));
    final data = draft.toMap();
    expect(draft.matchesStored(data), isTrue);
    expect(draft.matchesStored({...data, 'totalPaisa': 1}), isFalse);
    expect(draft.matchesStored({...data, 'delivery': {'name': 'Other'}}), isFalse);
    expect(draft.matchesStored({...data, 'items': []}), isFalse);
  });
  test('invalid delivery cannot form a draft', () {
    expect(() => OrderDraft(delivery: DeliveryDetails(name: '', phone: '', city: '', address: ''),
      cart: CartContents([item()])), throwsFormatException);
  });
}
