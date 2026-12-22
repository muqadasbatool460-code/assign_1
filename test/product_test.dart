import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/product.dart';

void main() {
  Map<String, dynamic> valid() => {
    'id': 'ignored-payload-id', 'name': ' Wireless Headphones ',
    'description': 'Padded ear cups', 'price': 3499.50, 'imageUrl': 'assets/products/headphones.png',
  };

  test('Firestore document ID and exact paisa are used', () {
    final product = Product.fromMap('headphones', valid());
    expect(product.id, 'headphones');
    expect(product.name, 'Wireless Headphones');
    expect(product.pricePaisa, 349950);
    expect(product.price, 3499.5);
  });
  test('missing optional fields use safe defaults', () {
    final product = Product.fromMap('p', {'name': 'Example', 'price': 0});
    expect(product.description, '');
    expect(product.imageUrl, '');
    expect(product.pricePaisa, 0);
  });
  test('rejects missing or invalid required fields and prices', () {
    for (final price in [null, '10', -1, double.nan, double.infinity, 12.345, 1000000001]) {
      expect(() => Product.fromMap('p', {...valid(), 'price': price}), throwsFormatException);
    }
    expect(() => Product.fromMap('p', {...valid(), 'name': '  '}), throwsFormatException);
    expect(() => Product.fromMap('', valid()), throwsFormatException);
  });
  test('PKR formatting uses groups and two fractional digits when needed', () {
    expect(formatPkr(0), 'Rs 0');
    expect(formatPkr(349900), 'Rs 3,499');
    expect(formatPkr(123456789), 'Rs 1,234,567.89');
    expect(formatPkr(105), 'Rs 1.05');
  });
}
