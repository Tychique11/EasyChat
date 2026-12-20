import 'package:flutter/material.dart';

/// Pilote le thème clair / sombre / système de l'application (contrat du
/// bloc 0.11).
///
/// Le Membre 1 fournit ce contrôleur via `ChangeNotifierProvider` et branche
/// `EasyChatApp(themeMode: controller.mode)`. Chaque [setMode] notifie ses
/// auditeurs.
class ThemeController extends ChangeNotifier {
  ThemeController({ThemeMode initialMode = ThemeMode.system})
    : _mode = initialMode;

  ThemeMode _mode;

  /// Mode courant : `system`, `light` ou `dark`.
  ThemeMode get mode => _mode;

  /// Change le mode de thème et prévient l'interface.
  void setMode(ThemeMode value) {
    _mode = value;
    notifyListeners();
  }
}
