import 'package:shared_preferences/shared_preferences.dart';
import '../controllers/app_settings_controller.dart';

/// Simple local persistence. Safe to replace with Firestore later if needed.
class SettingsRepository {
  static const _kThemeKey = 'app_theme_choice'; // 'system' | 'light' | 'dark'
  static const _kTopKKey = 'rag_top_k';        // int, default 5

  Future<ThemeChoice?> readThemeChoice() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_kThemeKey);
    switch (value) {
      case 'light':
        return ThemeChoice.light;
      case 'dark':
        return ThemeChoice.dark;
      case 'system':
        return ThemeChoice.system;
      default:
        return null;
    }
  }

  Future<void> writeThemeChoice(ThemeChoice choice) async {
    final prefs = await SharedPreferences.getInstance();
    final str = switch (choice) {
      ThemeChoice.system => 'system',
      ThemeChoice.light => 'light',
      ThemeChoice.dark => 'dark',
    };
    await prefs.setString(_kThemeKey, str);
  }

  // ---- Top-K persistence ----
  Future<int?> readTopK() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kTopKKey);
  }

  Future<void> writeTopK(int topK) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kTopKKey, topK);
  }
}
