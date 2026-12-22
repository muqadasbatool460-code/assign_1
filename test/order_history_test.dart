import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/order_history.dart';

Map<String, dynamic> savedData() => {
  'delivery': {'name': 'Ayesha', 'phone': '03001234567', 'city': 'Lahore', 'address': 'House 1'},
  'items': [{'productId': 'p', 'name': 'Original product', 'quantity': 2,
    'unitPricePaisa': 12345, 'lineTotalPaisa': 24690}],
  'totalPaisa': 24690, 'itemCount': 2, 'status': 'placed',
};
SavedOrder saved(String id, int day) => SavedOrder.fromMap(id, savedData(), DateTime.utc(2026, 12, day));

void main() {
  test('reads immutable original prices and delivery', () {
    final data = savedData();
    final order = SavedOrder.fromMap('id', data, DateTime.utc(2026));
    (data['items'] as List).clear();
    expect(order.items.single.unitPricePaisa, 12345);
    expect(order.totalPaisa, 24690);
    expect(order.delivery.address, 'House 1');
    expect(() => order.items.clear(), throwsUnsupportedError);
  });
  test('history sorts newest first and breaks date ties by ID', () {
    final history = OrderHistory([saved('a', 1), saved('b', 2), saved('c', 2)]);
    expect(history.orders.map((o) => o.id), ['c', 'b', 'a']);
  });
  test('invalid total and count rejected', () {
    for (final key in ['totalPaisa', 'itemCount']) {
      expect(() => SavedOrder.fromMap('id', savedData()..[key] = 0, DateTime.utc(2026)), throwsFormatException);
    }
  });
  test('invalid item and duplicate product rejected', () {
    final data = savedData();
    final items = data['items'] as List;
    items.add(items.first);
    expect(() => SavedOrder.fromMap('id', data, DateTime.utc(2026)), throwsFormatException);
    items.removeLast();
    (items.first as Map)['quantity'] = -1;
    expect(() => SavedOrder.fromMap('id', data, DateTime.utc(2026)), throwsFormatException);
  });
  test('missing or malformed delivery rejected', () {
    final data = savedData()..['delivery'] = {'name': 'Ayesha'};
    expect(() => SavedOrder.fromMap('id', data, DateTime.utc(2026)), throwsFormatException);
  });
}
