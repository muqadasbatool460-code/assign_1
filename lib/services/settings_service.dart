import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class ThemePreferences {
  Future<bool?> readDarkMode();
  Future<void> writeDarkMode(bool value);
}

class DeviceThemePreferences implements ThemePreferences {
  DeviceThemePreferences() : _preferences = SharedPreferencesAsync();
  final SharedPreferencesAsync _preferences;
  static const key = 'dark_mode';

  @override
  Future<bool?> readDarkMode() => _preferences.getBool(key);

  @override
  Future<void> writeDarkMode(bool value) => _preferences.setBool(key, value);
}

/// One device-wide preference, shared by every route and authenticated account.
class ThemeSettings extends ChangeNotifier {
  ThemeSettings(this._preferences);
  final ThemePreferences _preferences;
  bool _darkMode = false;
  bool _saving = false;
  bool _readFailed = false;
  bool _disposed = false;
  bool get darkMode => _darkMode;
  bool get saving => _saving;
  bool get readFailed => _readFailed;

  /// Called before runApp, so a stored dark theme is applied on first frame.
  Future<void> restore() async {
    try {
      _darkMode = await _preferences.readDarkMode() ?? false;
      _readFailed = false;
    } catch (_) {
      _darkMode = false;
      _readFailed = true;
    }
    if (!_disposed) notifyListeners();
  }

  /// Change the visible theme only after the preference write succeeds.
  Future<bool> setDarkMode(bool value) async {
    if (_disposed || _saving) return false;
    if (value == _darkMode && !_readFailed) return true;
    _saving = true;
    notifyListeners();
    try {
      await _preferences.writeDarkMode(value);
      _darkMode = value;
      _readFailed = false;
      return true;
    } catch (_) {
      return false;
    } finally {
      _saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
