import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pilote le thème clair / sombre / système de l'application.
///
/// Le choix explicite est enregistré localement afin qu'un redémarrage ne le
/// remplace pas par le mode système.
class ThemeController extends ChangeNotifier {
  ThemeController({ThemeMode initialMode = ThemeMode.system})
    : _mode = initialMode;

  static const String preferenceKey = 'easychat.theme_mode';

  ThemeMode _mode;

  /// Mode courant : `system`, `light` ou `dark`.
  ThemeMode get mode => _mode;

  /// Recharge le dernier choix explicite au démarrage.
  Future<void> load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final stored = preferences.getString(preferenceKey);
      final restored = switch (stored) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => null,
      };
      if (restored != null && restored != _mode) {
        _mode = restored;
        notifyListeners();
      }
    } catch (_) {
      // Si le stockage local manque, on garde le mode système par défaut.
    }
  }

  /// Change et persiste le mode de thème.
  Future<void> setMode(ThemeMode value) async {
    if (_mode != value) {
      _mode = value;
      notifyListeners();
    }
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(preferenceKey, value.name);
    } catch (_) {
      // Le choix reste appliqué en mémoire, même sans stockage local.
    }
  }
}
