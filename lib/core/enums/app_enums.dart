/// Langues prises en charge par EasyChat.
///
/// Contrat commun : tous les modules utilisent ces valeurs et leurs codes pour
/// Firestore, la traduction MyMemory, le STT et le TTS.
///
/// Les codes sont ceux attendus par MyMemory (`zh-CN` pour le chinois), tandis
/// que [localeCode] fournit les locales complètes attendues par
/// `speech_to_text` et `flutter_tts`.
enum AppLanguage { fr, en, es, de, it, pt, ar, zh, ja, ko }

extension AppLanguageX on AppLanguage {
  /// Code court stocké dans Firestore et envoyé à MyMemory.
  String get code => switch (this) {
    AppLanguage.fr => 'fr',
    AppLanguage.en => 'en',
    AppLanguage.es => 'es',
    AppLanguage.de => 'de',
    AppLanguage.it => 'it',
    AppLanguage.pt => 'pt',
    AppLanguage.ar => 'ar',
    AppLanguage.zh => 'zh-CN',
    AppLanguage.ja => 'ja',
    AppLanguage.ko => 'ko',
  };

  /// Locale complète attendue par `speech_to_text` et `flutter_tts`.
  String get localeCode => switch (this) {
    AppLanguage.fr => 'fr_FR',
    AppLanguage.en => 'en_US',
    AppLanguage.es => 'es_ES',
    AppLanguage.de => 'de_DE',
    AppLanguage.it => 'it_IT',
    AppLanguage.pt => 'pt_PT',
    AppLanguage.ar => 'ar_SA',
    AppLanguage.zh => 'zh_CN',
    AppLanguage.ja => 'ja_JP',
    AppLanguage.ko => 'ko_KR',
  };

  /// Libellé français affiché dans les sélecteurs.
  String get displayName => switch (this) {
    AppLanguage.fr => 'Français',
    AppLanguage.en => 'English',
    AppLanguage.es => 'Espagnol',
    AppLanguage.de => 'Allemand',
    AppLanguage.it => 'Italien',
    AppLanguage.pt => 'Portugais',
    AppLanguage.ar => 'Arabe',
    AppLanguage.zh => 'Chinois',
    AppLanguage.ja => 'Japonais',
    AppLanguage.ko => 'Coréen',
  };

  /// Pastille courte affichée dans les puces de langue.
  String get shortCode => switch (this) {
    AppLanguage.zh => 'ZH',
    _ => code.substring(0, 2).toUpperCase(),
  };

  /// Cible par défaut : FR ↔ EN, toute autre langue vers le français.
  AppLanguage get other => switch (this) {
    AppLanguage.en => AppLanguage.fr,
    _ => AppLanguage.en,
  };

  static AppLanguage fromCode(String? code) {
    final normalized = code?.toLowerCase().replaceAll('_', '-');
    return switch (normalized) {
      'en' || 'en-us' || 'english' => AppLanguage.en,
      'es' || 'es-es' || 'spanish' => AppLanguage.es,
      'de' || 'de-de' || 'german' => AppLanguage.de,
      'it' || 'it-it' || 'italian' => AppLanguage.it,
      'pt' || 'pt-pt' || 'portuguese' => AppLanguage.pt,
      'ar' || 'ar-sa' || 'arabic' => AppLanguage.ar,
      'zh' || 'zh-cn' || 'chinese' => AppLanguage.zh,
      'ja' || 'ja-jp' || 'japanese' => AppLanguage.ja,
      'ko' || 'ko-kr' || 'korean' => AppLanguage.ko,
      _ => AppLanguage.fr,
    };
  }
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
