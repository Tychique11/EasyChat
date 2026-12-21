import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/enums/app_enums.dart';

/// Traduction FR ↔ EN via le service gratuit MyMemory.
///
/// Aucune clé d'API n'est nécessaire. En cas d'erreur réseau, de délai dépassé
/// ou de réponse inexploitable, le texte d'origine est renvoyé : l'application
/// reste donc utilisable hors ligne et sur les plateformes sans Firebase.
class TranslationService {
  TranslationService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<String> translate(
    String text, {
    required AppLanguage from,
    required AppLanguage to,
  }) async {
    final source = text.trim();
    if (source.isEmpty || from == to) {
      return text;
    }

    try {
      final uri = Uri.https(
        'api.mymemory.translated.net',
        '/get',
        <String, String>{
          'q': source,
          'langpair': '${from.code}|${to.code}',
        },
      );

      final response = await _client.get(uri).timeout(
        const Duration(seconds: 8),
      );
      if (response.statusCode != 200) {
        return text;
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['responseData'];
      if (data is! Map<String, dynamic>) {
        return text;
      }
      final translated = data['translatedText'];
      if (translated is! String || translated.trim().isEmpty) {
        return text;
      }
      return _decodeEntities(translated);
    } catch (_) {
      return text;
    }
  }

  /// Libère le client HTTP interne (les clients injectés restent la propriété
  /// de l'appelant).
  void close() {
    _client.close();
  }

  static String _decodeEntities(String value) => value
      .replaceAll('&#39;', "'")
      .replaceAll('&quot;', '"')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&');
}
