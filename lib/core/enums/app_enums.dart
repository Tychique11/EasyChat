import 'dart:ui' show Locale;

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

  /// Locale Material correspondante (sélecteurs de date, formatage…).
  Locale get locale {
    final parts = localeCode.split('_');
    return Locale(parts.first, parts.last);
  }

  /// Nom de la langue dans sa propre langue (autonyme), lisible dans les 10
  /// langues de l'interface sans traduction supplémentaire.
  String get displayName => switch (this) {
    AppLanguage.fr => 'Français',
    AppLanguage.en => 'English',
    AppLanguage.es => 'Español',
    AppLanguage.de => 'Deutsch',
    AppLanguage.it => 'Italiano',
    AppLanguage.pt => 'Português',
    AppLanguage.ar => 'العربية',
    AppLanguage.zh => '中文',
    AppLanguage.ja => '日本語',
    AppLanguage.ko => '한국어',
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

  /// Tentative d'analyse d'un code stocké (sans repli implicite).
  static AppLanguage? tryFromCode(String? code) {
    final normalized = code?.trim().toLowerCase().replaceAll('_', '-');
    return switch (normalized) {
      'fr' || 'fr-fr' || 'french' || 'français' || 'francais' => AppLanguage.fr,
      'en' || 'en-us' || 'en-gb' || 'english' => AppLanguage.en,
      'es' || 'es-es' || 'spanish' => AppLanguage.es,
      'de' || 'de-de' || 'german' => AppLanguage.de,
      'it' || 'it-it' || 'italian' => AppLanguage.it,
      'pt' || 'pt-pt' || 'pt-br' || 'portuguese' => AppLanguage.pt,
      'ar' || 'ar-sa' || 'arabic' => AppLanguage.ar,
      'zh' || 'zh-cn' || 'zh-tw' || 'chinese' => AppLanguage.zh,
      'ja' || 'ja-jp' || 'japanese' => AppLanguage.ja,
      'ko' || 'ko-kr' || 'korean' => AppLanguage.ko,
      _ => null,
    };
  }

  static AppLanguage fromCode(String? code) =>
      tryFromCode(code) ?? AppLanguage.fr;

  /// Détecte la langue depuis la locale du système (Android / iOS / desktop).
  /// Retombe sur l'anglais si la langue du téléphone n'est pas prise en charge.
  static AppLanguage fromLocale(Locale? locale) {
    final languageCode = locale?.languageCode;
    return tryFromCode(languageCode) ?? AppLanguage.en;
  }

  /// Locale BCP 47 attendue par le moteur TTS (`fr-FR`, `en-US`, …).
  ///
  /// `flutter_tts` transmet cette valeur telle quelle au moteur natif, qui
  /// analyse une balise BCP 47 avec des tirets. Avec un underscore
  /// (`fr_FR`), Android retombe sur la voix par défaut et peut lire du texte
  /// français avec une voix anglaise.
  String get ttsLocaleCode => localeCode.replaceAll('_', '-');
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
