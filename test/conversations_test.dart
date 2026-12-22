import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easy_chat/core/mock/demo_store.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/features/chat/conversations_screen.dart';
import 'package:easy_chat/features/chat/chat_service.dart';
import 'package:easy_chat/features/friends/friend_service.dart';

void main() {
  setUp(() => DemoStore.reset());

  Widget buildApp() => MaterialApp(
    home: ConversationsScreen(
      viewer: SampleData.me,
      friendService: FriendService(demo: true),
      chatService: ChatService(demo: true),
    ),
  );

  testWidgets('la liste affiche les personnes et le champ de recherche', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Messages'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Léa Martin'), findsOneWidget);
    expect(find.text('John Carter'), findsOneWidget);
    expect(find.text('EasyChat'), findsNothing);
  });

  testWidgets('la recherche filtre les personnes par nom', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'john');
    await tester.pumpAndSettle();

    expect(find.text('John Carter'), findsOneWidget);
    expect(find.text('Léa Martin'), findsNothing);
  });

  testWidgets('ouvrir une conversation non amie demande un message', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('John Carter'));
    await tester.pumpAndSettle();

    expect(find.text('Écrire à John Carter'), findsOneWidget);
    expect(find.textContaining('un seul message'), findsOneWidget);
  });
}
