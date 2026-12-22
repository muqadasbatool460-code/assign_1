import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product.dart';

class CatalogueResult {
  const CatalogueResult(this.products, {this.skipped = 0});
  final List<Product> products;
  final int skipped;
}

abstract class ProductRepository {
  Future<CatalogueResult> loadProducts();
  Future<Product?> loadProduct(String id);
}

class FirestoreProductRepository implements ProductRepository {
  FirestoreProductRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<CatalogueResult> loadProducts() async {
    // Server reads intentionally surface connectivity errors for the manual's
    // retry test instead of disguising an offline cache as a fresh catalogue.
    final snapshot = await _firestore.collection('products').get(
      const GetOptions(source: Source.server),
    );
    final products = <Product>[];
    var skipped = 0;
    for (final doc in snapshot.docs) {
      try {
        products.add(Product.fromMap(doc.id, doc.data()));
      } on FormatException {
        skipped++;
      }
    }
    if (products.isEmpty && skipped > 0) {
      throw const FormatException('No valid products in the catalogue.');
    }
    products.sort((a, b) {
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return byName == 0 ? a.id.compareTo(b.id) : byName;
    });
    return CatalogueResult(List.unmodifiable(products), skipped: skipped);
  }

  @override
  Future<Product?> loadProduct(String id) async {
    final doc = await _firestore.collection('products').doc(id).get(
      const GetOptions(source: Source.server),
    );
    final data = doc.data();
    return data == null ? null : Product.fromMap(doc.id, data);
  }
}
