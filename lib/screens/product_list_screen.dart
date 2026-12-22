import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/cart_service.dart';
import '../services/order_service.dart';
import '../services/order_history_service.dart';
import 'orders_screen.dart';
import '../services/android_order_notifications.dart';
import '../services/notifying_order_repository.dart';
import '../services/product_service.dart';
import '../services/profile_service.dart';
import '../services/firebase_location_session.dart';
import '../services/device_location_platform.dart';
import 'profile_screen.dart';
import 'cart_screen.dart';
import 'login_screen.dart';
import 'home_screen.dart';
import 'main_navigation_host.dart';

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  late final ProductRepository _repository;
  late CartService _cart;
  late ProfileRepository _profileRepository;
  late LocationSession _profileLocationSession;
  late OrderHistoryRepository _historyRepository;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _profile;
  String? _uid;
  bool _loggingOut = false;
  bool _redirecting = false;
  StreamSubscription<void>? _notificationTaps;
  StreamSubscription<User?>? _authChanges;
  ValueNotifier<int> _tab = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _repository = FirestoreProductRepository();
    _authChanges = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted || _redirecting || _uid == null || user?.uid == _uid) return;
      // External sign-out/account switch invalidates all protected routes,
      // including order details that contain historical delivery information.
      if (user == null) {
        _goToLogin();
      } else {
        _redirecting = true;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const ProductListScreen()),
          (route) => false,
        );
      }
    });
    _notificationTaps = orderNotifications.taps.listen((_) {
      if (!mounted || _loggingOut || _redirecting || _uid == null ||
          FirebaseAuth.instance.currentUser?.uid != _uid) {
        return;
      }
      // A warm tap opens ShopEase. Select Home if the host is visible, but
      // never pop a user's active checkout, cart or product detail route.
      if (ModalRoute.of(context)?.isCurrent == true) {
        FocusManager.instance.primaryFocus?.unfocus();
        _tab.value = 0;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && FirebaseAuth.instance.currentUser != null &&
          ModalRoute.of(context)?.isCurrent == true) {
        unawaited(orderNotifications.requestPermissionOnce());
      }
    });
  }

  void _goToLogin() {
    if (!mounted || _redirecting) return;
    _redirecting = true;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _loggingOut = true);
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {
      if (mounted) {
        setState(() => _loggingOut = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not log out. Please try again.')),
        );
      }
      return;
    }
    _goToLogin();
  }

  @override
  void dispose() {
    _notificationTaps?.cancel();
    _authChanges?.cancel();
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _goToLogin());
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_uid != user.uid) {
      // The keyed host is recreated if the authenticated account changes.
      // A new user must not inherit the previous user's tab or widget state.
      if (_uid != null) {
        final previous = _tab;
        _tab = ValueNotifier<int>(0);
        WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
      }
      _uid = user.uid;
      _cart = CartService(userId: user.uid);
      _profileRepository = ProfileService(userId: user.uid);
      _profileLocationSession = FirebaseLocationSession.capture();
      _historyRepository = FirestoreOrderHistoryRepository(userId: user.uid);
      _profile = FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots();
    }
    final cart = _cart;
    final profileRepository = _profileRepository;
    final locationSession = _profileLocationSession;
    final orderRepository = NotifyingOrderRepository(
      OrderService(userId: user.uid), orderNotifications,
      sessionIsCurrent: () => locationSession.isCurrent && !_redirecting && !_loggingOut,
    );
    return MainNavigationHost(
      key: ValueKey(user.uid),
      controller: _tab,
      enabled: !_loggingOut,
      appBar: AppBar(title: const Text('ShopEase'), actions: [
        IconButton(
          tooltip: 'Open cart',
          icon: const Icon(Icons.shopping_cart_outlined),
          onPressed: _loggingOut ? null : () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => CartScreen(repository: cart, profileRepository: profileRepository,
              locationSession: locationSession, orderRepository: orderRepository,
              onOrderPlaced: () {
                if (mounted && _uid == user.uid && !_redirecting &&
                    FirebaseAuth.instance.currentUser?.uid == user.uid) {
                  _tab.value = 0;
                }
              })),
          ),
        ),
        PopupMenuButton<String>(
          enabled: !_loggingOut,
          onSelected: (value) { if (value == 'logout') _logout(); },
          itemBuilder: (_) => const [PopupMenuItem(value: 'logout', child: Text('Log out'))],
        ),
      ]),
      orders: OrdersScreen(repository: _historyRepository,
        locationSession: _profileLocationSession),
      profile: ProfileScreen(email: user.email ?? '',
        repository: _profileRepository, enabled: !_loggingOut, onLogout: _logout,
        locationSession: _profileLocationSession),
      home: HomeScreen(
        profile: _profile!,
        repository: _repository, onAddToCart: _cart.addProduct,
      ),
    );
  }
}
