import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Opened once in main() before the app starts, then injected with
/// `sharedPreferencesProvider.overrideWithValue(prefs)`.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (_) =>
      throw UnimplementedError('Override sharedPreferencesProvider in main()'),
);

// ------------------------------------------------------------ dark / light
const _themeKey = 'theme_mode'; // 'system' | 'light' | 'dark'

class ThemeModeNotifier extends Notifier<ThemeMode> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  ThemeMode build() => ThemeMode.values.firstWhere(
        (m) => m.name == _prefs.getString(_themeKey),
        orElse: () => ThemeMode.system,
      );

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await _prefs.setString(_themeKey, mode.name);
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

// --------------------------------------------------------------- language
// 'en' | 'fr' | 'ar', absent = device language
const _localeKey = 'language_code';

/// null = follow the device language.
class LocaleNotifier extends Notifier<Locale?> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  Locale? build() {
    final code = _prefs.getString(_localeKey);
    return code == null ? null : Locale(code);
  }

  Future<void> set(Locale? locale) async {
    state = locale;
    if (locale == null) {
      await _prefs.remove(_localeKey);
    } else {
      await _prefs.setString(_localeKey, locale.languageCode);
    }
  }
}

final localeProvider =
    NotifierProvider<LocaleNotifier, Locale?>(LocaleNotifier.new);
