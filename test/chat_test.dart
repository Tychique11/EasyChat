import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/features/chat/chat_screen.dart';
import 'package:easy_chat/features/chat/chat_service.dart';
import 'package:easy_chat/models/chat_message.dart';

class FakeChatService extends Fake implements ChatService {
  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) {
    return Stream.value(
      SampleData.messages
          .where((message) => message.conversationId == conversationId)
          .toList(),
    );
  }

  @override
  Future<void> sendMessage(ChatMessage message, {bool intro = false}) async {}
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
      MaterialApp(home: ChatScreen(chatService: fakeChatService)),
    );

    await tester.pump();

    expect(find.text('Salut ! On se teste en français ?'), findsOneWidget);

    expect(
      find.text('Bien sûr, je vais essayer un message vocal.'),
      findsOneWidget,
    );
  });

  testWidgets('ChatScreen aligne correctement les messages', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: ChatScreen(chatService: fakeChatService)),
    );

    await tester.pump();

    final firstBubble = tester.widget<Align>(
      find
          .ancestor(
            of: find.text('Salut ! On se teste en français ?'),
            matching: find.byType(Align),
          )
          .first,
    );

    final secondBubble = tester.widget<Align>(
      find
          .ancestor(
            of: find.text('Bien sûr, je vais essayer un message vocal.'),
            matching: find.byType(Align),
          )
          .first,
    );

    expect(firstBubble.alignment, Alignment.centerLeft);
    expect(secondBubble.alignment, Alignment.centerLeft);
  });
}
