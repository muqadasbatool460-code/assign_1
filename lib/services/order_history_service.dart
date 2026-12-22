import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/order_history.dart';

abstract class OrderHistoryRepository {
  Stream<OrderHistory> watchOrders();
}

/// Bound to a single authenticated account. No client-selected UID in queries.
class FirestoreOrderHistoryRepository implements OrderHistoryRepository {
  FirestoreOrderHistoryRepository({required String userId, FirebaseAuth? auth,
    FirebaseFirestore? firestore}) : _uid = userId,
      _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  final String _uid;
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  void _checkSession() {
    if (_auth.currentUser?.uid != _uid) {
      throw StateError('Your session has changed. Sign in again.');
    }
  }

  @override
  Stream<OrderHistory> watchOrders() async* {
    _checkSession();
    // Include all documents so malformed records without a timestamp can be
    // reported rather than silently excluded by orderBy. Sort parsed data locally.
    await for (final snapshot in _firestore.collection('users').doc(_uid)
        .collection('orders').snapshots(includeMetadataChanges: true)) {
      _checkSession();
      final orders = <SavedOrder>[];
      var invalid = 0;
      for (final doc in snapshot.docs) {
        if (doc.metadata.hasPendingWrites) continue;
        try {
          final data = doc.data();
          final stamp = data['createdAt'];
          if (stamp is! Timestamp) throw const FormatException('Missing order date');
          orders.add(SavedOrder.fromMap(doc.id, data, stamp.toDate()));
        } on FormatException {
          invalid++;
        }
      }
      yield OrderHistory(orders, invalidCount: invalid,
        fromCache: snapshot.metadata.isFromCache);
    }
  }
}
