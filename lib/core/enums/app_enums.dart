/// Langues prises en charge par EasyChat.
///
/// Contrat commun : tous les modules utilisent ces valeurs et leurs codes
/// (`fr` / `en`) pour Firestore, la traduction, le STT et le TTS.
enum AppLanguage { fr, en }

extension AppLanguageX on AppLanguage {
  /// Code court stocké dans Firestore et attendu par les services.
  String get code => switch (this) {
    AppLanguage.fr => 'fr',
    AppLanguage.en => 'en',
  };

  /// Locale complète attendue par `speech_to_text` et `flutter_tts`.
  String get localeCode => switch (this) {
    AppLanguage.fr => 'fr_FR',
    AppLanguage.en => 'en_US',
  };

  String get displayName => switch (this) {
    AppLanguage.fr => 'Français',
    AppLanguage.en => 'English',
  };

  /// Langue cible par défaut lors d'une conversation FR <-> EN.
  AppLanguage get other => switch (this) {
    AppLanguage.fr => AppLanguage.en,
    AppLanguage.en => AppLanguage.fr,
  };

  static AppLanguage fromCode(String? code) => switch (code?.toLowerCase()) {
    'en' || 'en_us' || 'en-us' || 'english' => AppLanguage.en,
    _ => AppLanguage.fr,
  };
}

/// Mode de saisie préféré, enregistré dans le profil (Membre 2).
enum InteractionMode { text, voice }

extension InteractionModeX on InteractionMode {
  String get code => switch (this) {
    InteractionMode.text => 'text',
    InteractionMode.voice => 'voice',
  };

  static InteractionMode fromCode(String? code) =>
      switch (code?.toLowerCase()) {
        'voice' || 'vocal' => InteractionMode.voice,
        _ => InteractionMode.text,
      };
}
