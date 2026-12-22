import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/models/cart_item.dart';
import 'package:shopease/models/order.dart';
import 'package:shopease/models/product.dart';
import 'package:shopease/services/notifying_order_repository.dart';
import 'package:shopease/services/order_notifications.dart';
import 'package:shopease/services/order_service.dart';

class MemoryFlags implements NotificationPreferences {
  final flags = <String>{};
  bool fail = false;
  @override
  Future<bool> readFlag(String key) async => flags.contains(key);
  @override
  Future<void> writeFlag(String key) async {
    if (fail) throw StateError('storage failed');
    flags.add(key);
  }
}

class FakePlatform implements OrderNotificationPlatform {
  bool ready = true;
  bool allowed = true;
  bool failPost = false;
  int initializes = 0, requests = 0;
  final shown = <String>[];
  void Function()? tap;
  Completer<void>? pending;
  @override
  Future<bool> initialize(void Function() onTap) async {
    initializes++;
    tap = onTap;
    return ready;
  }
  @override
  Future<bool> enabled() async => allowed;
  @override
  Future<void> requestPermission() async { requests++; }
  @override
  Future<void> showOrder(String orderId) async {
    shown.add(orderId);
    if (failPost) throw StateError('uncertain native response');
    if (pending != null) await pending!.future;
  }
}

class FakeOrders implements OrderRepository {
  bool fail = false;
  Completer<OrderReceipt>? pending;
  @override
  String newAttemptId() => 'attempt-1';
  @override
  Future<OrderReceipt> placeOrder(String attemptId, OrderDraft draft) async {
    if (fail) throw const CartChangedException();
    if (pending != null) return pending!.future;
    return OrderReceipt(id: attemptId, totalPaisa: draft.totalPaisa);
  }
}

final draft = OrderDraft(
  delivery: DeliveryDetails(name: 'Ayesha', phone: '03001234567',
    city: 'Lahore', address: 'House 1'),
  cart: CartContents([const CartItem(productId: 'p', quantity: 1,
    product: Product(id: 'p', name: 'Sample', description: '', pricePaisa: 100, imageUrl: ''))]),
);

Future<void> flush() => Future<void>.delayed(Duration.zero);

void main() {
  test('initialization is shared and tap events are forwarded', () async {
    final platform = FakePlatform();
    final service = OrderNotifications(platform, MemoryFlags());
    await Future.wait([service.initialize(), service.initialize()]);
    expect(platform.initializes, 1);
    final tapped = service.taps.first;
    platform.tap!();
    await tapped;
  });
  test('denial or dismissal prompts once even after service recreation', () async {
    final flags = MemoryFlags();
    final platform = FakePlatform()..allowed = false;
    final service = OrderNotifications(platform, flags);
    await Future.wait([service.requestPermissionOnce(), service.requestPermissionOnce()]);
    await OrderNotifications(platform, flags).requestPermissionOnce();
    expect(platform.requests, 1);
    expect(flags.flags, contains(OrderNotifications.permissionKey));
  });
  test('already granted permission needs no prompt', () async {
    final platform = FakePlatform();
    await OrderNotifications(platform, MemoryFlags()).requestPermissionOnce();
    expect(platform.requests, 0);
  });
  test('denied permission suppresses notification without claiming order', () async {
    final flags = MemoryFlags();
    final platform = FakePlatform()..allowed = false;
    final service = OrderNotifications(platform, flags);
    await service.notifyOrder('id');
    expect(platform.shown, isEmpty);
    expect(flags.flags, isEmpty);
    platform.allowed = true;
    await service.notifyOrder('id');
    expect(platform.shown, ['id']);
  });
  test('unsupported platform never prompts or posts', () async {
    final platform = FakePlatform()..ready = false;
    final service = OrderNotifications(platform, MemoryFlags());
    await service.requestPermissionOnce();
    await service.notifyOrder('id');
    expect(platform.requests, 0);
    expect(platform.shown, isEmpty);
  });
  test('overlapping calls and restart do not repeat a claimed order', () async {
    final flags = MemoryFlags();
    final platform = FakePlatform()..pending = Completer<void>();
    final service = OrderNotifications(platform, flags);
    final first = service.notifyOrder('id');
    await flush();
    await service.notifyOrder('id');
    platform.pending!.complete();
    await first;
    await OrderNotifications(platform, flags).notifyOrder('id');
    expect(platform.shown, ['id']);
  });
  test('separate orders can each post', () async {
    final platform = FakePlatform();
    final service = OrderNotifications(platform, MemoryFlags());
    await service.notifyOrder('a');
    await service.notifyOrder('b');
    expect(platform.shown, ['a', 'b']);
  });
  test('ambiguous native failure retains claim and never throws', () async {
    final platform = FakePlatform()..failPost = true;
    final flags = MemoryFlags();
    final service = OrderNotifications(platform, flags);
    await service.notifyOrder('id');
    await service.notifyOrder('id');
    expect(platform.shown, ['id']);
    expect(flags.flags, contains(OrderNotifications.orderKey('id')));
  });
  test('storage failure does not post without durable claim', () async {
    final platform = FakePlatform();
    final service = OrderNotifications(platform, MemoryFlags()..fail = true);
    await service.notifyOrder('id');
    expect(platform.shown, isEmpty);
  });
  test('changed authenticated session suppresses post', () async {
    final platform = FakePlatform();
    await OrderNotifications(platform, MemoryFlags()).notifyOrder('id', sessionIsCurrent: () => false);
    expect(platform.shown, isEmpty);
  });
  test('repository only notifies after a confirmed receipt', () async {
    final platform = FakePlatform();
    final orders = FakeOrders()..pending = Completer<OrderReceipt>();
    final repo = NotifyingOrderRepository(orders, OrderNotifications(platform, MemoryFlags()));
    expect(repo.newAttemptId(), 'attempt-1');
    final result = repo.placeOrder('attempt-1', draft);
    await flush();
    expect(platform.shown, isEmpty);
    orders.pending!.complete(const OrderReceipt(id: 'attempt-1', totalPaisa: 100));
    expect((await result).id, 'attempt-1');
    await flush();
    expect(platform.shown, ['attempt-1']);
  });
  test('failed transaction does not notify', () async {
    final platform = FakePlatform();
    final repo = NotifyingOrderRepository(FakeOrders()..fail = true,
      OrderNotifications(platform, MemoryFlags()));
    await expectLater(repo.placeOrder('attempt-1', draft), throwsA(isA<CartChangedException>()));
    await flush();
    expect(platform.shown, isEmpty);
  });
  test('native failure cannot invalidate receipt or repeat on receipt recovery', () async {
    final platform = FakePlatform()..failPost = true;
    final repo = NotifyingOrderRepository(FakeOrders(), OrderNotifications(platform, MemoryFlags()));
    expect((await repo.placeOrder('attempt-1', draft)).totalPaisa, 100);
    await flush();
    expect((await repo.placeOrder('attempt-1', draft)).totalPaisa, 100);
    await flush();
    expect(platform.shown, ['attempt-1']);
  });
}
