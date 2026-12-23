import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/features/chat/chat_screen.dart';
import 'package:easy_chat/features/chat/chat_service.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:easy_chat/services/voice/voice_note_codec.dart';

class FakeChatService extends Fake implements ChatService {
  @override
  Stream<List<ChatMessage>> watchMessages(
    String conversationId, {
    String? viewerId,
  }) {
    return Stream.value(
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
  }) async {
    return SampleData.messages
        .where((message) => message.conversationId == conversationId)
        .take(limit)
        .toList(growable: false);
  }

  @override
  Future<ChatMessage> sendMessage(
    ChatMessage message, {
    VoiceNote? voiceNote,
  }) async => message;
}

void main() {
  late FakeChatService fakeChatService;

  setUp(() {
    fakeChatService = FakeChatService();
  });

  testWidgets('ChatScreen affiche les messages de démonstration', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChatScreen(
          conversationId:
              '62Y3AfLHu7gawHuQwLzSHS9tVTS2_Uxl2q8r20sShlE0Om1qWCws7ooX2',
          peerId: 'Uxl2q8r20sShlE0Om1qWCws7ooX2',
          peerName: 'Bradley Hounkpe',
          chatService: fakeChatService,
        ),
      ),
    );

    await tester.pump();

    expect(
      find.text('Salut ! On teste la messagerie en temps réel ?'),
      findsOneWidget,
    );
    expect(
      find.text('Yes, I receive your messages instantly.'),
      findsOneWidget,
    );
  });

  testWidgets('ChatScreen aligne correctement les messages', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChatScreen(
          conversationId:
              '62Y3AfLHu7gawHuQwLzSHS9tVTS2_Uxl2q8r20sShlE0Om1qWCws7ooX2',
          peerId: 'Uxl2q8r20sShlE0Om1qWCws7ooX2',
          peerName: 'Bradley Hounkpe',
          chatService: fakeChatService,
        ),
      ),
    );

    await tester.pump();

    final firstBubble = tester.widget<Align>(
      find
          .ancestor(
            of: find.text('Salut ! On teste la messagerie en temps réel ?'),
            matching: find.byType(Align),
          )
          .first,
    );

    final secondBubble = tester.widget<Align>(
      find
          .ancestor(
            of: find.text('Yes, I receive your messages instantly.'),
            matching: find.byType(Align),
          )
          .first,
    );

    expect(firstBubble.alignment, Alignment.centerLeft);
    expect(secondBubble.alignment, Alignment.centerRight);
  });
}
