import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/order.dart';
import '../models/product.dart';

abstract class OrderRepository {
  String newAttemptId();
  Future<OrderReceipt> placeOrder(String attemptId, OrderDraft draft);
}

/// One document ID per checkout attempt. Retries of an uncertain commit use
/// the same ID and immutable draft. Order and purchased cart deletions commit
/// together, or neither does. All reads occur before the first write.
class OrderService implements OrderRepository {
  OrderService({required String userId, FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _uid = userId, _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final String _uid;
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  void _checkSession() {
    if (_auth.currentUser?.uid != _uid) {
      throw StateError('Your session has changed. Sign in again.');
    }
  }

  DocumentReference<Map<String, dynamic>> get _user =>
      _firestore.collection('users').doc(_uid);

  @override
  String newAttemptId() {
    _checkSession();
    return _user.collection('orders').doc().id;
  }

  @override
  Future<OrderReceipt> placeOrder(String attemptId, OrderDraft draft) async {
    _checkSession();
    if (!RegExp(r'^[A-Za-z0-9]{20}$').hasMatch(attemptId)) {
      throw ArgumentError('Invalid order attempt ID.');
    }
    final orderRef = _user.collection('orders').doc(attemptId);
    return _firestore.runTransaction<OrderReceipt>((transaction) async {
      final existing = await transaction.get(orderRef);
      _checkSession();
      if (existing.exists) {
        // A previous attempt may have committed before its response arrived.
        // Never delete newly added cart items when recovering that receipt.
        final saved = existing.data();
        if (saved == null || !draft.matchesStored(saved)) {
          throw StateError('Order receipt does not match this attempt.');
        }
        return OrderReceipt(id: attemptId, totalPaisa: draft.totalPaisa);
      }
      final purchased = <DocumentReference<Map<String, dynamic>>>[];
      for (final line in draft.lines) {
        final itemRef = _user.collection('cart').doc(line.productId);
        final productRef = _firestore.collection('products').doc(line.productId);
        final item = (await transaction.get(itemRef)).data();
        final data = (await transaction.get(productRef)).data();
        _checkSession();
        if (item == null || item['productId'] != line.productId ||
            item['quantity'] is! int || item['quantity'] != line.quantity || data == null) {
          throw const CartChangedException();
        }
        final Product current;
        try {
          current = Product.fromMap(line.productId, data);
        } on FormatException {
          throw const CartChangedException();
        }
        if (current.pricePaisa != line.unitPricePaisa || current.name != line.name) {
          throw const CartChangedException();
        }
        purchased.add(itemRef);
      }
      _checkSession();
      transaction.set(orderRef, {
        ...draft.toMap(), 'createdAt': FieldValue.serverTimestamp(),
      });
      for (final itemRef in purchased) {
        transaction.delete(itemRef);
      }
      return OrderReceipt(id: attemptId, totalPaisa: draft.totalPaisa);
    });
  }
}
