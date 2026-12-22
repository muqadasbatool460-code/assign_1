import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/cart_item.dart';
import '../models/product.dart';
import '../utils/bounded_async.dart';

abstract class CartRepository {
  Future<CartContents> loadCart();
  Future<void> addProduct(String productId);
  Future<void> changeQuantity(String productId, int delta);
  Future<void> removeProduct(String productId);
}

/// Owner-scoped Firestore cart. The existing Phase 01A document format is
/// retained. All quantity edits use transactions, not stale UI quantities.
class CartService implements CartRepository {
  CartService({FirebaseAuth? auth, FirebaseFirestore? firestore, String? userId})
      : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _expectedUid = userId;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final String? _expectedUid;

  User _requireUser() {
    final user = _auth.currentUser;
    if (user == null || (_expectedUid != null && user.uid != _expectedUid)) {
      throw StateError('Your session has changed. Sign in again.');
    }
    return user;
  }

  void _checkSession(String uid) {
    if (_requireUser().uid != uid) throw StateError('Your session has changed.');
  }

  void _validateId(String productId) {
    if (productId.isEmpty || productId.contains('/')) {
      throw ArgumentError.value(productId, 'productId', 'Invalid product ID');
    }
  }

  @override
  Future<CartContents> loadCart() async {
    final user = _requireUser();
    final snapshot = await _firestore.collection('users').doc(user.uid)
        .collection('cart').get(const GetOptions(source: Source.server));
    _checkSession(user.uid);
    final items = await mapInBatches<QueryDocumentSnapshot<Map<String, dynamic>>, CartItem>(
      snapshot.docs, maxConcurrent: 12,
      beforeBatch: () => _checkSession(user.uid), convert: (doc) async {
      final data = doc.data();
      // The path is authoritative; do not trust a conflicting stored ID.
      final quantity = data['productId'] == doc.id
          ? CartItem.parseQuantity(data['quantity']) : null;
      final productDoc = await _firestore.collection('products').doc(doc.id)
          .get(const GetOptions(source: Source.server));
      final productData = productDoc.data();
      Product? product;
      if (productData != null) {
        try {
          product = Product.fromMap(doc.id, productData);
        } on FormatException {
          // Keep the row visible so the user can remove an invalid product.
        }
      }
      return CartItem(productId: doc.id, quantity: quantity, product: product);
    });
    _checkSession(user.uid);
    items.sort((a, b) {
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return byName == 0 ? a.productId.compareTo(b.productId) : byName;
    });
    return CartContents(items);
  }

  @override
  Future<void> addProduct(String productId) async {
    _validateId(productId);
    final user = _requireUser();
    final item = _firestore.collection('users').doc(user.uid)
        .collection('cart').doc(productId);
    final product = _firestore.collection('products').doc(productId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(item);
      final productSnapshot = await transaction.get(product);
      _checkSession(user.uid);
      final productData = productSnapshot.data();
      if (productData == null) throw StateError('Product is no longer available.');
      Product.fromMap(productId, productData);
      final data = snapshot.data();
      final quantity = data == null ? 0 : CartItem.parseQuantity(data['quantity']);
      if (quantity == null || (data != null && data['productId'] != productId)) {
        throw StateError('Invalid cart item. Remove it before adding again.');
      }
      if (quantity >= CartItem.maxQuantity) throw StateError('Maximum quantity is 500.');
      transaction.set(item, {
        'productId': productId,
        'quantity': quantity + 1,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
  }

  @override
  Future<void> changeQuantity(String productId, int delta) async {
    _validateId(productId);
    if (delta != 1 && delta != -1) throw ArgumentError.value(delta, 'delta');
    final user = _requireUser();
    final item = _firestore.collection('users').doc(user.uid)
        .collection('cart').doc(productId);
    final product = _firestore.collection('products').doc(productId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(item);
      final productSnapshot = await transaction.get(product);
      _checkSession(user.uid);
      final data = snapshot.data();
      final quantity = CartItem.parseQuantity(data?['quantity']);
      if (quantity == null || data?['productId'] != productId) {
        throw StateError('Cart item changed. Refresh your cart.');
      }
      final productData = productSnapshot.data();
      if (productData == null) throw StateError('Product is no longer available.');
      Product.fromMap(productId, productData);
      final next = quantity + delta;
      if (next < 1) throw StateError('Minimum quantity is one. Use Remove.');
      if (next > CartItem.maxQuantity) throw StateError('Maximum quantity is 500.');
      transaction.set(item, {
        'productId': productId,
        'quantity': next,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
  }

  @override
  Future<void> removeProduct(String productId) async {
    _validateId(productId);
    final user = _requireUser();
    final item = _firestore.collection('users').doc(user.uid)
        .collection('cart').doc(productId);
    // A transaction fails offline instead of presenting a queued removal as
    // confirmed. Deletion also works for an invalid or discontinued product.
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(item);
      _checkSession(user.uid);
      if (snapshot.exists) transaction.delete(item);
    });
  }
}
