import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/features/chat/chat_screen.dart';
import 'package:easy_chat/features/chat/chat_service.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:easy_chat/services/translation/translation_service.dart';
import 'package:easy_chat/services/voice/voice_note_codec.dart';

class _FakeChatService extends Fake implements ChatService {
  _FakeChatService(this.messages);

  final List<ChatMessage> messages;

  @override
  Stream<List<ChatMessage>> watchMessages(
    String conversationId, {
    String? viewerId,
  }) => Stream<List<ChatMessage>>.value(messages);

  @override
  void resetMessagesPagination([String? conversationId]) {}

  @override
  Future<List<ChatMessage>> loadMessagesPage(
    String conversationId, {
    int limit = 30,
    String? viewerId,
  }) async => const <ChatMessage>[];

  @override
  Future<ChatMessage> sendMessage(
    ChatMessage message, {
    VoiceNote? voiceNote,
  }) async => message;
}

class _FakeTranslation extends Fake implements TranslationService {
  final List<({String text, AppLanguage from, AppLanguage to})> calls =
      <({String text, AppLanguage from, AppLanguage to})>[];
  String result = 'Bonjour, comment vas-tu aujourd’hui ?';

  @override
  Future<String> translate(
    String text, {
    required AppLanguage from,
    required AppLanguage to,
  }) async {
    calls.add((text: text, from: from, to: to));
    return result;
  }
}

ChatMessage _message({
  required String id,
  required String text,
  required AppLanguage originalLang,
  String? translatedText,
  AppLanguage targetLang = AppLanguage.en,
}) {
  return ChatMessage(
    id: id,
    conversationId: 'conv-p4',
    senderId: 'peer-1',
    senderName: 'Bradley Hounkpe',
    originalText: text,
    translatedText: translatedText,
    originalLang: originalLang,
    targetLang: targetLang,
    createdAt: DateTime(2026, 1, 1, 12),
  );
}

Widget _screen(
  _FakeChatService service, {
  TranslationService? translation,
  Future<bool> Function(String text, AppLanguage lang)? onSpeak,
}) {
  return MaterialApp(
    home: ChatScreen(
      conversationId: 'conv-p4',
      peerId: 'peer-1',
      peerName: 'Bradley Hounkpe',
      chatService: service,
      translation: translation,
      onSpeak: onSpeak,
    ),
  );
}

void main() {
  testWidgets(
    'détecte la langue réelle : pas de « Traduire » pour un message déjà '
    'en français et lecture avec la voix française',
    (tester) async {
      final spoken = <({String text, AppLanguage lang})>[];
      final service = _FakeChatService(<ChatMessage>[
        _message(
          id: 'm-fr',
          text: 'Bonjour, comment allez-vous aujourd’hui ?',
          // Métadonnée erronée : le texte est réellement français.
          originalLang: AppLanguage.en,
        ),
      ]);

      await tester.pumpWidget(
        _screen(
          service,
          onSpeak: (text, lang) async {
            spoken.add((text: text, lang: lang));
            return true;
          },
        ),
      );
      await tester.pump();

      expect(find.text('Traduire'), findsNothing);
      await tester.tap(find.byIcon(Icons.volume_up_outlined));
      await tester.pump();

      expect(spoken.single.text, 'Bonjour, comment allez-vous aujourd’hui ?');
      expect(spoken.single.lang, AppLanguage.fr);
    },
  );

  testWidgets(
    'message réellement anglais : « Traduire » traduit vers le français puis '
    'la lecture utilise le texte traduit et la voix française',
    (tester) async {
      final spoken = <({String text, AppLanguage lang})>[];
      final translation = _FakeTranslation();
      final service = _FakeChatService(<ChatMessage>[
        _message(
          id: 'm-en',
          text: 'Hello, how are you today?',
          // Métadonnée erronée : le texte est réellement anglais.
          originalLang: AppLanguage.fr,
        ),
      ]);

      await tester.pumpWidget(
        _screen(
          service,
          translation: translation,
          onSpeak: (text, lang) async {
            spoken.add((text: text, lang: lang));
            return true;
          },
        ),
      );
      await tester.pump();

      expect(find.text('Traduire'), findsOneWidget);
      await tester.tap(find.text('Traduire'));
      await tester.pumpAndSettle();

      expect(translation.calls, hasLength(1));
      expect(translation.calls.single.text, 'Hello, how are you today?');
      expect(translation.calls.single.from, AppLanguage.en);
      expect(translation.calls.single.to, AppLanguage.fr);
      expect(find.text(translation.result), findsOneWidget);

      final speakButton = find.byIcon(Icons.volume_up_outlined);
      await tester.ensureVisible(speakButton);
      await tester.tap(speakButton);
      await tester.pump();

      expect(spoken.single.text, translation.result);
      expect(spoken.single.lang, AppLanguage.fr);
    },
  );

  testWidgets('prévient quand la voix n’est pas installée', (tester) async {
    final service = _FakeChatService(<ChatMessage>[
      _message(
        id: 'm-fr',
        text: 'Bonjour tout le monde',
        originalLang: AppLanguage.fr,
      ),
    ]);

    await tester.pumpWidget(
      _screen(service, onSpeak: (text, lang) async => false),
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.volume_up_outlined));
    await tester.pump();

    expect(
      find.text(AppStrings(AppLanguage.fr).voiceNotInstalled),
      findsOneWidget,
    );
  });
}
