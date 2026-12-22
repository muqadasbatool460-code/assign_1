/// A catalogue entry. Firestore's document ID is the canonical product ID.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.description,
    required this.pricePaisa,
    required this.imageUrl,
  });

  final String id;
  final String name;
  final String description;
  final int pricePaisa;
  final String imageUrl;

  double get price => pricePaisa / 100;

  factory Product.fromMap(String id, Map<String, dynamic> data) {
    final name = data['name'];
    final price = data['price'];
    if (id.isEmpty || name is! String || name.trim().isEmpty ||
        price is! num || !price.isFinite || price < 0 || price > 1000000000) {
      throw FormatException('Invalid catalogue product: $id');
    }
    final paisa = (price * 100).round();
    if ((price * 100 - paisa).abs() > 0.0001) {
      throw FormatException('Product price has more than two decimal places: $id');
    }
    final description = data['description'];
    final image = data['imageUrl'];
    return Product(
      id: id,
      name: name.trim(),
      description: description is String ? description.trim() : '',
      pricePaisa: paisa,
      imageUrl: image is String ? image.trim() : '',
    );
  }
}

/// Currency formatting without another dependency; store money in integer paisa.
String formatPkr(int paisa) {
  final whole = (paisa ~/ 100).toString();
  final grouped = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write(',');
    grouped.write(whole[i]);
  }
  final remainder = paisa % 100;
  return 'Rs $grouped${remainder == 0 ? '' : '.${remainder.toString().padLeft(2, '0')}'}';
}
