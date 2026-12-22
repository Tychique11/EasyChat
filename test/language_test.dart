import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
}
