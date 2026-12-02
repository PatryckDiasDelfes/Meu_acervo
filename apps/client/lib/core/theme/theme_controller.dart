import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends ChangeNotifier {
  ThemeController(this._preferences, this._mode);

  static const preferenceKey = 'appearance_theme';
  final SharedPreferencesAsync _preferences;
  ThemeMode _mode;
  ThemeMode get mode => _mode;

  static Future<ThemeController> load() async {
    final preferences = SharedPreferencesAsync();
    ThemeMode mode = ThemeMode.system;
    try {
      mode = switch (await preferences.getString(preferenceKey)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } catch (_) {
      // The system theme remains available without local storage.
    }
    return ThemeController(preferences, mode);
  }

  Future<void> select(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    await _preferences.setString(preferenceKey, mode.name);
  }
}
