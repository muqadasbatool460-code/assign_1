import 'dart:async';
import '../models/order.dart';
import 'order_service.dart';
import 'order_notifications.dart';

/// Decorate the existing repository, outside its Firestore transaction.
/// A rejected transaction cannot reach the notifier; a recovered receipt can,
/// but the local persistent claim prevents duplicate alerts.
class NotifyingOrderRepository implements OrderRepository {
  NotifyingOrderRepository(this._orders, this._notifications,
      {this.sessionIsCurrent});
  final OrderRepository _orders;
  final OrderNotifications _notifications;
  final bool Function()? sessionIsCurrent;

  @override
  String newAttemptId() => _orders.newAttemptId();

  @override
  Future<OrderReceipt> placeOrder(String attemptId, OrderDraft draft) async {
    final receipt = await _orders.placeOrder(attemptId, draft);
    unawaited(_notifications.notifyOrder(receipt.id, sessionIsCurrent: sessionIsCurrent));
    return receipt;
  }
}
