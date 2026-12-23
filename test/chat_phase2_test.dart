import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easy_chat/core/mock/demo_store.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/features/chat/chat_screen.dart';
import 'package:easy_chat/features/chat/chat_service.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:easy_chat/services/voice/voice_note_codec.dart';

class _ControllableChatService extends Fake implements ChatService {
  final List<Completer<ChatMessage>> sends = <Completer<ChatMessage>>[];

  @override
  Stream<List<ChatMessage>> watchMessages(
    String conversationId, {
    String? viewerId,
  }) {
    return Stream<List<ChatMessage>>.value(
      SampleData.messages
          .where((message) => message.conversationId == conversationId)
          .toList(),
    );
  }

  @override
  void resetMessagesPagination([String? conversationId]) {}

  @override
  Future<List<ChatMessage>> loadMessagesPage(
    String conversationId, {
    int limit = 30,
    String? viewerId,
  }) async => const <ChatMessage>[];

  @override
  Future<ChatMessage> sendMessage(ChatMessage message, {VoiceNote? voiceNote}) {
    final completer = Completer<ChatMessage>();
    sends.add(completer);
    return completer.future;
  }
}

void main() {
  setUp(DemoStore.reset);

  test('ChatService découpe les whereIn par lots de 30 sans doublon', () {
    final ids = <String>[
      for (var i = 0; i < 65; i++) 'conv-$i',
      'conv-0',
      'conv-64',
    ];
    final chunks = ChatService.chunkIds(ids);
    expect(chunks.map((chunk) => chunk.length).toList(), <int>[30, 30, 5]);
    expect(chunks.expand((chunk) => chunk).toSet(), hasLength(65));
  });

  test(
    'mode démo : watchMessages limite à 30 et pagine les précédents',
    () async {
      DemoStore.messages.clear();
      for (var i = 0; i < 35; i++) {
        DemoStore.messages.add(
          ChatMessage(
            id: 'msg-$i',
            conversationId: 'conv-demo',
            senderId: 'u1',
            senderName: 'U1',
            originalText: 'Message $i',
            originalLang: SampleData.me.preferredLang,
            createdAt: DateTime(2026, 1, 1, 0, i),
          ),
        );
      }

      final service = ChatService(demo: true);

      final recent = await service.watchMessages('conv-demo').first;
      expect(recent, hasLength(30));
      expect(recent.first.id, 'msg-5');
      expect(recent.last.id, 'msg-34');

      final firstPage = await service.loadMessagesPage('conv-demo');
      expect(firstPage.map((message) => message.id).toList(), <String>[
        'msg-0',
        'msg-1',
        'msg-2',
        'msg-3',
        'msg-4',
      ]);

      expect(await service.loadMessagesPage('conv-demo'), isEmpty);
    },
  );

  testWidgets(
    'un message envoyé s’affiche immédiatement puis échoue avec Réessayer',
    (tester) async {
      final service = _ControllableChatService();
      await tester.pumpWidget(
        MaterialApp(
          home: ChatScreen(
            conversationId: 'conv-1',
            peerId: 'peer-1',
            peerName: 'Bradley Hounkpe',
            chatService: service,
          ),
        ),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'Bonjour test');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();

      expect(find.text('Bonjour test'), findsOneWidget);
      expect(find.text('Envoi en cours…'), findsOneWidget);

      service.sends.last.completeError(StateError('offline'));
      await tester.pump();

      expect(find.text('Échec de l’envoi'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);

      await tester.tap(find.text('Réessayer'));
      await tester.pump();
      expect(service.sends, hasLength(2));
      expect(find.text('Envoi en cours…'), findsOneWidget);

      service.sends.last.complete(
        ChatMessage(
          id: 'saved-1',
          conversationId: 'conv-1',
          senderId: SampleData.me.id,
          senderName: SampleData.me.name,
          originalText: 'Bonjour test',
        ),
      );
      await tester.pump();

      expect(find.text('Envoyé'), findsOneWidget);
      expect(find.text('Échec de l’envoi'), findsNothing);
    },
  );
}
