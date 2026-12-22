import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'screens/splash_screen.dart';
import 'services/settings_service.dart';
import 'services/android_order_notifications.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  // Delivery addresses and pins are sensitive. Configure before any reads
  // or listeners: the native SDK may cache data in memory, not on disk.
  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
  final settings = ThemeSettings(DeviceThemePreferences());
  await settings.restore();
  await orderNotifications.initialize();
  runApp(ShopEaseApp(settings: settings));
}

class ShopEaseApp extends StatelessWidget {
  const ShopEaseApp({super.key, required this.settings,
    this.home = const SplashScreen()});
  final ThemeSettings settings;
  final Widget home;

  @override
  Widget build(BuildContext context) {
    return ThemeSettingsScope(settings: settings, child: ListenableBuilder(
      listenable: settings,
      builder: (context, child) => MaterialApp(
        title: 'ShopEase',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.light),
        darkTheme: AppTheme.build(Brightness.dark),
        themeMode: settings.darkMode ? ThemeMode.dark : ThemeMode.light,
        home: child,
      ),
      child: home,
    ));
  }
}
