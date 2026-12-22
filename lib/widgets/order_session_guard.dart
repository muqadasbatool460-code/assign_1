import 'dart:async';

// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/device_location_platform.dart';

/// A historical route belongs to its original authenticated session. Once
/// invalidated it cannot become active again, even if the same UID signs in.
class OrderSessionGuard extends StatefulWidget {
  const OrderSessionGuard({super.key, required this.session, required this.builder});

  final LocationSession? session;
  final Widget Function(BuildContext context, bool Function() isActive) builder;

  @override
  State<OrderSessionGuard> createState() => _OrderSessionGuardState();
}

class _OrderSessionGuardState extends State<OrderSessionGuard> {
  StreamSubscription<bool>? _subscription;
  bool _ended = false;

  bool _active() => mounted && !_ended && (widget.session?.isCurrent ?? true);

  void _end() {
    if (!mounted || _ended) return;
    setState(() => _ended = true);
  }

  @override
  void initState() {
    super.initState();
    final session = widget.session;
    _ended = session != null && !session.isCurrent;
    _subscription = session?.changes.listen((current) {
      if (!current) _end();
    }, onError: (Object _) => _end());
  }

  @override
  void didUpdateWidget(covariant OrderSessionGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session)) {
      // Never rebind an existing private order route to another session.
      _ended = true;
      _subscription?.cancel();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _active()
      ? widget.builder(context, _active)
      : const Center(child: Padding(padding: EdgeInsets.all(24),
        child: Text('Your session has ended. Sign in again.',
          textAlign: TextAlign.center)));
}
