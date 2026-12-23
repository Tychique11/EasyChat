import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easy_chat/features/shell/app_shell.dart';

void main() {
  testWidgets('la coque propose Messages, Appels et Paramètres', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AppShell(
          messages: const Center(child: Text('ecran-messages')),
          calls: const Center(child: Text('ecran-appels')),
          settings: const Center(child: Text('ecran-settings')),
        ),
      ),
    );

    expect(find.text('ecran-messages'), findsOneWidget);
    expect(find.bySemanticsLabel('Messages'), findsOneWidget);
    expect(find.bySemanticsLabel('Appels'), findsOneWidget);
    expect(find.bySemanticsLabel('Paramètres'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Appels'));
    await tester.pumpAndSettle();
    expect(find.text('ecran-appels'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Paramètres'));
    await tester.pumpAndSettle();
    expect(find.text('ecran-settings'), findsOneWidget);
  });
}
