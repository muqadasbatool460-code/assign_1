// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// One Scaffold for three destinations. IndexedStack retains each tab's
/// mounted widget tree, including the catalogue future and scroll position.
/// Selection survives rotation and routes above this host, not process death.
class MainNavigationHost extends StatefulWidget {
  const MainNavigationHost({
    super.key,
    required this.home,
    required this.appBar,
    required this.profile,
    required this.orders,
    this.controller,
    this.enabled = true,
  });

  final Widget home;
  final Widget profile;
  final Widget orders;
  final PreferredSizeWidget appBar;
  final ValueNotifier<int>? controller;
  final bool enabled;

  @override
  State<MainNavigationHost> createState() => _MainNavigationHostState();
}

class _MainNavigationHostState extends State<MainNavigationHost> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _selectedIndex = _validIndex(widget.controller?.value);
    widget.controller?.addListener(_syncSelection);
  }

  @override
  void didUpdateWidget(covariant MainNavigationHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_syncSelection);
      widget.controller?.addListener(_syncSelection);
      _selectedIndex = _validIndex(widget.controller?.value);
    }
  }

  int _validIndex(int? index) => index != null && index >= 0 && index < 3 ? index : 0;

  void _syncSelection() {
    final index = _validIndex(widget.controller?.value);
    if (index != _selectedIndex) setState(() => _selectedIndex = index);
  }

  void _select(int index) {
    if (!widget.enabled || index == _selectedIndex) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final controller = widget.controller;
    if (controller != null) {
      controller.value = index;
    } else {
      setState(() => _selectedIndex = index);
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_syncSelection);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: widget.appBar,
      body: AbsorbPointer(
        absorbing: !widget.enabled,
        child: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _selectedIndex,
            sizing: StackFit.expand,
            children: [
              TickerMode(enabled: _selectedIndex == 0, child: widget.home),
              TickerMode(enabled: _selectedIndex == 1, child: widget.profile),
              TickerMode(enabled: _selectedIndex == 2, child: widget.orders),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        key: const ValueKey('main-bottom-navigation'),
        selectedIndex: _selectedIndex,
        onDestinationSelected: widget.enabled ? _select : null,
        indicatorColor: colors.secondary.withValues(alpha: 0.35),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Orders',
          ),
        ],
      ),
    );
  }
}
