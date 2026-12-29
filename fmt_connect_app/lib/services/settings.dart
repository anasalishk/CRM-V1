import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

/// App-wide preferences: theme + the web app URL used for sending.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs);
  static late AppSettings instance;

  final SharedPreferences _prefs;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    instance = AppSettings._(prefs);
  }

  ThemeMode get themeMode {
    switch (_prefs.getString('theme')) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  set themeMode(ThemeMode m) {
    _prefs.setString('theme', m.name);
    notifyListeners();
  }

  /// Show names from the phone's contacts (when the permission is given).
  bool get usePhonebook => _prefs.getBool('use_phonebook') ?? true;

  set usePhonebook(bool v) {
    _prefs.setBool('use_phonebook', v);
    notifyListeners();
  }

  bool get askedForContacts => _prefs.getBool('asked_contacts') ?? false;

  set askedForContacts(bool v) => _prefs.setBool('asked_contacts', v);

  String get apiBase {
    final v = _prefs.getString('api_base') ?? AppConfig.defaultApiBase;
    return normalizeBase(v);
  }

  set apiBase(String v) {
    _prefs.setString('api_base', normalizeBase(v));
    notifyListeners();
  }

  bool get hasApiBase => apiBase.isNotEmpty;

  static String normalizeBase(String v) {
    var s = v.trim();
    if (s.isEmpty) return '';
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      s = 'https://$s';
    }
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }
}
