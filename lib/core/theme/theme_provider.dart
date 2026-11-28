import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeNotifier extends ChangeNotifier {
  ThemeNotifier(this._prefs)
      : _themeMode = _loadTheme(_prefs),
        _customTextScaleFactor = _loadTextScaleFactor(_prefs);

  static const String _themeKey = 'theme_mode';
  static const String _textScaleKey = 'text_scale_factor';
  final SharedPreferences _prefs;
  ThemeMode _themeMode;
  double? _customTextScaleFactor;

  ThemeMode get themeMode => _themeMode;
  double? get customTextScaleFactor => _customTextScaleFactor;

  static ThemeMode _loadTheme(SharedPreferences prefs) {
    try {
      final theme = prefs.getString(_themeKey);
      if (theme == 'light') return ThemeMode.light;
      if (theme == 'dark') return ThemeMode.dark;
      if (theme == 'system') return ThemeMode.system;
    } catch (_) {
      // Fallback for any storage issues
    }
    return ThemeMode.light; // Default to light as requested
  }

  static double? _loadTextScaleFactor(SharedPreferences prefs) {
    try {
      final val = prefs.getDouble(_textScaleKey);
      if (val != null && val > 0) return val;
    } catch (_) {}
    return null;
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();

    String themeStr;
    switch (mode) {
      case ThemeMode.light:
        themeStr = 'light';
        break;
      case ThemeMode.dark:
        themeStr = 'dark';
        break;
      case ThemeMode.system:
        themeStr = 'system';
        break;
    }
    await _prefs.setString(_themeKey, themeStr);
  }

  Future<void> setTextScaleFactor(double? scale) async {
    if (_customTextScaleFactor == scale) return;
    _customTextScaleFactor = scale;
    notifyListeners();

    if (scale == null) {
      await _prefs.remove(_textScaleKey);
    } else {
      await _prefs.setDouble(_textScaleKey, scale);
    }
  }
}
