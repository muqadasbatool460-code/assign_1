import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/services/settings_service.dart';
import 'package:shopease/services/settings_actions.dart';

class MemoryThemePreferences implements ThemePreferences {
  bool? value;
  bool failRead = false, failWrite = false;
  int writes = 0;
  Completer<void>? pending;
  @override
  Future<bool?> readDarkMode() async {
    if (failRead) throw StateError('read failure');
    return value;
  }
  @override
  Future<void> writeDarkMode(bool value) async {
    writes++;
    if (pending != null) await pending!.future;
    if (failWrite) throw StateError('write failure');
    this.value = value;
  }
}

void main() {
  test('defaults to light when no preference exists', () async {
    final settings = ThemeSettings(MemoryThemePreferences());
    await settings.restore();
    expect(settings.darkMode, isFalse);
    settings.dispose();
  });
  test('saved choice restores in a new controller', () async {
    final prefs = MemoryThemePreferences();
    final first = ThemeSettings(prefs);
    expect(await first.setDarkMode(true), isTrue);
    first.dispose();
    final second = ThemeSettings(prefs);
    await second.restore();
    expect(second.darkMode, isTrue);
    expect(await second.setDarkMode(false), isTrue);
    second.dispose();
    final third = ThemeSettings(prefs);
    await third.restore();
    expect(third.darkMode, isFalse);
    third.dispose();
  });
  test('failed preference write keeps prior theme and permits retry', () async {
    final prefs = MemoryThemePreferences()..failWrite = true;
    final settings = ThemeSettings(prefs);
    expect(await settings.setDarkMode(true), isFalse);
    expect(settings.darkMode, isFalse);
    expect(settings.saving, isFalse);
    prefs.failWrite = false;
    expect(await settings.setDarkMode(true), isTrue);
    expect(settings.darkMode, isTrue);
    settings.dispose();
  });
  test('failed read uses light fallback and can recover', () async {
    final prefs = MemoryThemePreferences()..failRead = true;
    final settings = ThemeSettings(prefs);
    await settings.restore();
    expect(settings.darkMode, isFalse);
    expect(settings.readFailed, isTrue);
    expect(await settings.setDarkMode(true), isTrue);
    expect(settings.readFailed, isFalse);
    settings.dispose();
  });
  test('pending writes block overlapping toggles', () async {
    final prefs = MemoryThemePreferences()..pending = Completer<void>();
    final settings = ThemeSettings(prefs);
    final first = settings.setDarkMode(true);
    expect(settings.saving, isTrue);
    expect(await settings.setDarkMode(false), isFalse);
    expect(settings.darkMode, isFalse);
    expect(prefs.writes, 1);
    prefs.pending!.complete();
    expect(await first, isTrue);
    expect(settings.darkMode, isTrue);
    settings.dispose();
  });
  test('disposing controller during write does not notify listeners', () async {
    final prefs = MemoryThemePreferences()..pending = Completer<void>();
    final settings = ThemeSettings(prefs);
    final first = settings.setDarkMode(true);
    settings.dispose();
    prefs.pending!.complete();
    expect(await first, isTrue);
  });
  test('support URI has the specified recipient and encoded subject', () {
    final uri = NativeSettingsActions.supportUri(email: 'test@example.com');
    expect(uri.scheme, 'mailto');
    expect(uri.path, 'test@example.com');
    expect(uri.query, 'subject=ShopEase%20help');
    expect(uri.queryParameters['subject'], 'ShopEase help');
    expect(NativeSettingsActions.shareMessage, 'I shop on ShopEase. Try it!');
  });
}
