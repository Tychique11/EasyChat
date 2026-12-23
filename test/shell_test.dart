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
    expect(find.text('Messages'), findsWidgets);
    expect(find.text('Appels'), findsWidgets);
    expect(find.text('Paramètres'), findsWidgets);

    await tester.tap(find.text('Appels').last);
    await tester.pumpAndSettle();
    expect(find.text('ecran-appels'), findsOneWidget);

    await tester.tap(find.text('Paramètres').last);
    await tester.pumpAndSettle();
    expect(find.text('ecran-settings'), findsOneWidget);
  });
}
