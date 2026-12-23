import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/l10n/app_strings.dart';

/// Règles de validation des formulaires d'authentification (Membre 2).
///
/// Fonctions pures, sans dépendance Flutter ni Firebase : directement
/// testables dans `test/auth_test.dart`. Les messages suivent la langue
/// active (français par défaut).
abstract final class AuthValidators {
  static final RegExp _emailPattern = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');

  /// Nom affiché : obligatoire, 2 à 40 caractères.
  static String? name(String? value, [AppLanguage language = AppLanguage.fr]) {
    final s = AppStrings(language);
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return s.errNameEmpty;
    }
    if (text.length < 2) {
      return s.errNameShort;
    }
    if (text.length > 40) {
      return s.errNameLong;
    }
    return null;
  }

  /// Adresse e-mail : obligatoire et format `nom@domaine.tld`.
  static String? email(String? value, [AppLanguage language = AppLanguage.fr]) {
    final s = AppStrings(language);
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return s.errEmailEmpty;
    }
    if (!_emailPattern.hasMatch(text)) {
      return s.errEmailInvalid;
    }
    return null;
  }

  /// Mot de passe : obligatoire, 6 caractères minimum (règle Firebase).
  static String? password(
    String? value, [
    AppLanguage language = AppLanguage.fr,
  ]) {
    final s = AppStrings(language);
    final text = value ?? '';
    if (text.isEmpty) {
      return s.errPasswordEmpty;
    }
    if (text.length < 6) {
      return s.errPasswordShort;
    }
    return null;
  }
}
