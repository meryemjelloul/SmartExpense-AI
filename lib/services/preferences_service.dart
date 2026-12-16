import 'package:shared_preferences/shared_preferences.dart';

/// Préférences utilisateur stockées localement hors-ligne.
class PreferencesService {
  PreferencesService._();

  static const String _keyAutoClassify = 'auto_classify_enabled';

  static Future<bool> isAutoClassifyEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyAutoClassify) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setAutoClassifyEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyAutoClassify, enabled);
    } catch (_) {}
  }
}
