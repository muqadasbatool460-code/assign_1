import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'login_screen.dart';
import 'product_list_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();
    _navigationTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      final user = FirebaseAuth.instance.currentUser;
      final nextScreen = user == null
          ? const LoginScreen()
          : const ProductListScreen();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => nextScreen),
      );
    });
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF172A5A),
      body: SafeArea(child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.shopping_cart, size: 110, color: Color(0xFFF4AB3E)),
            SizedBox(height: 18),
            Text('ShopEase', style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Text('Shop smart, shop easy', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 16)),
          ],
        ),
        ),
      )),
    );
  }
}
