/// Règles de validation des formulaires d'authentification (Membre 2).
///
/// Fonctions pures, sans dépendance Flutter ni Firebase : directement
/// testables dans `test/auth_test.dart`.
abstract final class AuthValidators {
  static final RegExp _emailPattern = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');

  /// Nom affiché : obligatoire, 2 à 40 caractères.
  static String? name(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return 'Entre ton nom affiché.';
    }
    if (text.length < 2) {
      return 'Le nom doit contenir au moins 2 caractères.';
    }
    if (text.length > 40) {
      return 'Le nom ne doit pas dépasser 40 caractères.';
    }
    return null;
  }

  /// Adresse e-mail : obligatoire et format `nom@domaine.tld`.
  static String? email(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return 'Entre ton adresse e-mail.';
    }
    if (!_emailPattern.hasMatch(text)) {
      return 'Adresse e-mail invalide (ex. nom@domaine.com).';
    }
    return null;
  }

  /// Mot de passe : obligatoire, 6 caractères minimum (règle Firebase).
  static String? password(String? value) {
    final text = value ?? '';
    if (text.isEmpty) {
      return 'Entre ton mot de passe.';
    }
    if (text.length < 6) {
      return 'Le mot de passe doit contenir au moins 6 caractères.';
    }
    return null;
  }
}
