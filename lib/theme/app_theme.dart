// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/settings_service.dart';

class AppTheme {
  static const navy = Color(0xFF172A5A);
  static const orange = Color(0xFFF4AB3E);
  static const lightBlue = Color(0xFF9DBBE3);

  static ThemeData build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final colors = ColorScheme.fromSeed(seedColor: navy, brightness: brightness)
        .copyWith(
          primary: dark ? lightBlue : navy,
          onPrimary: dark ? navy : Colors.white,
          secondary: orange,
          onSecondary: navy,
          primaryContainer: dark ? navy : lightBlue,
          onPrimaryContainer: dark ? lightBlue : navy,
          secondaryContainer: orange,
          onSecondaryContainer: navy,
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      appBarTheme: const AppBarThemeData(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        centerTitle: false,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          minimumSize: const Size(48, 50),
        ),
      ),
    );
  }
}

/// Placed above MaterialApp so settings are available on every route.
class ThemeSettingsScope extends InheritedNotifier<ThemeSettings> {
  const ThemeSettingsScope({super.key, required ThemeSettings settings,
    required super.child}) : super(notifier: settings);

  static ThemeSettings? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ThemeSettingsScope>()?.notifier;
}
