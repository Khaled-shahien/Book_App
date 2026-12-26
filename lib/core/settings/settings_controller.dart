import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Choices of the reader that belong to this phone.
class SettingsController extends GetxController {
  SettingsController(this._prefs)
    : _themeMode = Rx(
        ThemeMode.values.asNameMap()[_prefs.getString(_themeKey)] ??
            ThemeMode.system,
      ),
      _searches = RxList(_prefs.getStringList(_searchesKey) ?? const []),
      welcomeSeen = _prefs.getBool(_welcomeKey) ?? false;

  static const _themeKey = 'settings_theme';
  static const _searchesKey = 'settings_searches';
  static const _welcomeKey = 'settings_welcome_seen';
  static const _mostSearches = 8;

  final SharedPreferences _prefs;
  final Rx<ThemeMode> _themeMode;
  final RxList<String> _searches;

  /// Whether the first page was already shown when the app started.
  final bool welcomeSeen;

  ThemeMode get themeMode => _themeMode.value;

  /// The last searches, newest first.
  List<String> get searches => List.unmodifiable(_searches);

  void setThemeMode(ThemeMode mode) {
    _themeMode.value = mode;
    unawaited(_prefs.setString(_themeKey, mode.name));
  }

  void rememberSearch(String text) => _setSearches([
    text,
    ..._searches.where((old) => old.toLowerCase() != text.toLowerCase()),
  ]);

  void forgetSearch(String text) =>
      _setSearches(_searches.where((old) => old != text));

  void forgetSearches() => _setSearches(const []);

  void _setSearches(Iterable<String> searches) {
    _searches.value = searches.take(_mostSearches).toList();
    unawaited(_prefs.setStringList(_searchesKey, _searches.toList()));
  }

  void rememberWelcome() => unawaited(_prefs.setBool(_welcomeKey, true));
}
