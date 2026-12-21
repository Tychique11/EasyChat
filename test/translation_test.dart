import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/services/translation/translation_service.dart';

void main() {
  test('traduit via MyMemory et décode les entités HTML', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'api.mymemory.translated.net');
      expect(request.url.queryParameters['langpair'], 'fr|en');
      return Response(
        jsonEncode(<String, dynamic>{
          'responseData': <String, dynamic>{
            'translatedText': "I&#39;m fine",
          },
        }),
        200,
      );
    });

    final service = TranslationService(client: client);
    final result = await service.translate(
      "Je vais bien",
      from: AppLanguage.fr,
      to: AppLanguage.en,
    );

    expect(result, "I'm fine");
  });

  test('renvoie le texte original si le service échoue', () async {
    final client = MockClient((_) async => Response('erreur', 500));
    final service = TranslationService(client: client);

    expect(
      await service.translate(
        'Bonjour',
        from: AppLanguage.fr,
        to: AppLanguage.en,
      ),
      'Bonjour',
    );
  });

  test('ne fait pas de requête si les langues sont identiques', () async {
    var called = false;
    final client = MockClient((_) async {
      called = true;
      return Response('', 200);
    });
    final service = TranslationService(client: client);

    expect(
      await service.translate(
        'Bonjour',
        from: AppLanguage.fr,
        to: AppLanguage.fr,
      ),
      'Bonjour',
    );
    expect(called, isFalse);
  });
}
