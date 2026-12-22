import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easy_chat/core/mock/demo_store.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/features/chat/conversations_screen.dart';

void main() {
  setUp(() => DemoStore.reset());

  Widget buildApp() =>
      MaterialApp(home: ConversationsScreen(viewer: SampleData.me));

  testWidgets('la liste affiche les personnes et le champ de recherche', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('EasyChat'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Bradley Hounkpe'), findsOneWidget);
    expect(find.text('Mouchfiq Atchade'), findsOneWidget);
  });

  testWidgets('la recherche filtre les personnes par nom', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'mirabelle');
    await tester.pumpAndSettle();

    expect(find.text('Mirabelle DKP'), findsOneWidget);
    expect(find.text('Bradley Hounkpe'), findsNothing);
  });
}
