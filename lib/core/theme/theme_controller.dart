import 'package:flutter/material.dart';
import '../network/token_storage.dart';

/// Controla el tema de la app (Automático del teléfono / Claro / Oscuro)
/// persistiendo la preferencia localmente en TokenStorage.
class ThemeController extends ChangeNotifier {
  ThemeController(this._storage);

  final TokenStorage _storage;
  ThemeMode _themeMode = ThemeMode.system;

  ThemeMode get themeMode => _themeMode;
  bool get followSystem => _themeMode == ThemeMode.system;

  bool isDarkEffective(BuildContext context) {
    if (_themeMode == ThemeMode.dark) return true;
    if (_themeMode == ThemeMode.light) return false;
    return MediaQuery.platformBrightnessOf(context) == Brightness.dark;
  }

  Future<void> init() async {
    final saved = await _storage.readThemeMode();
    switch (saved) {
      case 'light':
        _themeMode = ThemeMode.light;
      case 'dark':
        _themeMode = ThemeMode.dark;
      default:
        _themeMode = ThemeMode.system;
    }
  }

  Future<void> setFollowSystem(bool follow, {required Brightness platformBrightness}) async {
    if (follow) {
      await setThemeMode(ThemeMode.system);
    } else {
      await setThemeMode(
        platformBrightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
      );
    }
  }

  Future<void> toggleDarkMode(bool dark) async {
    await setThemeMode(dark ? ThemeMode.dark : ThemeMode.light);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    final serialized = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _storage.saveThemeMode(serialized);
  }
}
