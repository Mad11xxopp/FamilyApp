import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);
ValueNotifier<Locale> localeNotifier = ValueNotifier(const Locale('en'));

const _kLocaleKey = 'selected_locale';

void toggleTheme(bool isDark) {
  themeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;
}

Future<void> loadSavedLocale() async {
  final prefs = await SharedPreferences.getInstance();
  final code = prefs.getString(_kLocaleKey);
  if (code != null) {
    localeNotifier.value = Locale(code);
  }
}

Future<void> setLocale(Locale locale) async {
  localeNotifier.value = locale;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_kLocaleKey, locale.languageCode);
}
