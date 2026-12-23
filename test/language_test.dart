import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/l10n/language_detector.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/features/profile/language_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher
        .clearLocaleTestValue();
  });

  test('EasyChat prend en charge dix langues', () {
    expect(AppLanguage.values, hasLength(10));
    expect(
      AppLanguage.values.map((language) => language.code).toList(),
      <String>['fr', 'en', 'es', 'de', 'it', 'pt', 'ar', 'zh-CN', 'ja', 'ko'],
    );
  });

  test('les locales STT/TTS couvrent toutes les langues', () {
    expect(AppLanguage.fr.localeCode, 'fr_FR');
    expect(AppLanguage.zh.localeCode, 'zh_CN');
    expect(AppLanguage.ko.localeCode, 'ko_KR');
    expect(
      AppLanguage.values.map((language) => language.localeCode).toSet(),
      hasLength(10),
    );
  });

  test('fromCode accepte les codes MyMemory et les locales', () {
    expect(AppLanguageX.fromCode('zh-CN'), AppLanguage.zh);
    expect(AppLanguageX.fromCode('pt_PT'), AppLanguage.pt);
    expect(AppLanguageX.fromCode('ko-kr'), AppLanguage.ko);
    expect(AppLanguageX.fromCode('inconnu'), AppLanguage.fr);
  });

  test('fromLocale retombe sur l’anglais hors des 10 langues', () {
    expect(AppLanguageX.fromLocale(const Locale('fr')), AppLanguage.fr);
    expect(AppLanguageX.fromLocale(const Locale('es', 'ES')), AppLanguage.es);
    expect(AppLanguageX.fromLocale(const Locale('zh', 'CN')), AppLanguage.zh);
    expect(AppLanguageX.fromLocale(const Locale('sw')), AppLanguage.en);
    expect(AppLanguageX.fromLocale(null), AppLanguage.en);
    expect(AppLanguageX.tryFromCode('inconnu'), isNull);
  });

  test('LanguageDetector reconnaît la langue réelle du texte', () {
    expect(
      LanguageDetector.detect('Salut ! On teste la messagerie en temps réel ?'),
      AppLanguage.fr,
    );
    expect(
      LanguageDetector.detect('Yes, I receive your messages instantly.'),
      AppLanguage.en,
    );
    expect(
      LanguageDetector.detect('Hola, ¿cómo estás hoy? Muchas gracias.'),
      AppLanguage.es,
    );
    expect(
      LanguageDetector.detect('Guten Tag, wie geht es dir heute?'),
      AppLanguage.de,
    );
    expect(
      LanguageDetector.detect('Ciao, come stai oggi? Grazie mille.'),
      AppLanguage.it,
    );
    expect(
      LanguageDetector.detect('Olá, como você está hoje? Obrigado.'),
      AppLanguage.pt,
    );
    expect(LanguageDetector.detect('مرحبا كيف حالك اليوم'), AppLanguage.ar);
    expect(LanguageDetector.detect('你好，今天怎么样？'), AppLanguage.zh);
    expect(LanguageDetector.detect('こんにちは、元気ですか？'), AppLanguage.ja);
    expect(LanguageDetector.detect('안녕하세요, 오늘 기분이 어때요?'), AppLanguage.ko);
    expect(LanguageDetector.detect('   '), isNull);
    expect(LanguageDetector.detect('12345'), isNull);
  });

  test(
    'premier lancement : suit la langue du téléphone, sinon anglais',
    () async {
      TestWidgetsFlutterBinding.instance.platformDispatcher.localeTestValue =
          const Locale('es');
      final spanish = LanguageController();
      await spanish.applySystemLanguage();
      expect(spanish.language, AppLanguage.es);
      expect(spanish.isAutoDetected, isTrue);
      spanish.dispose();

      TestWidgetsFlutterBinding.instance.platformDispatcher.localeTestValue =
          const Locale('sw');
      final unsupported = LanguageController();
      await unsupported.applySystemLanguage();
      expect(unsupported.language, AppLanguage.en);
      expect(unsupported.isAutoDetected, isTrue);
      unsupported.dispose();
    },
  );

  test(
    'le choix manuel reste prioritaire sur la langue du téléphone',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        LanguageController.manualLanguageKey: 'de',
      });
      TestWidgetsFlutterBinding.instance.platformDispatcher.localeTestValue =
          const Locale('fr');

      final controller = LanguageController();
      await controller.applySystemLanguage();
      expect(controller.language, AppLanguage.de);
      expect(controller.isAutoDetected, isFalse);

      await controller.load(SampleData.me);
      expect(controller.language, AppLanguage.de);
      expect(controller.user!.preferredLang, AppLanguage.de);

      await controller.setLanguage(AppLanguage.it);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(LanguageController.manualLanguageKey),
        AppLanguage.it.code,
      );
      controller.dispose();
    },
  );
}
