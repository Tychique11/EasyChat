import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easy_chat/features/shell/app_shell.dart';

void main() {
  testWidgets('la coque propose Messages, Notifications et Paramètres', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AppShell(
          messages: const Center(child: Text('ecran-messages')),
          notifications: const Center(child: Text('ecran-notifications')),
          settings: const Center(child: Text('ecran-settings')),
        ),
      ),
    );

    expect(find.text('ecran-messages'), findsOneWidget);
    expect(find.text('Messages'), findsWidgets);
    expect(find.text('Notifications'), findsWidgets);
    expect(find.text('Paramètres'), findsWidgets);

    await tester.tap(find.text('Notifications').last);
    await tester.pumpAndSettle();
    expect(find.text('ecran-notifications'), findsOneWidget);

    await tester.tap(find.text('Paramètres').last);
    await tester.pumpAndSettle();
    expect(find.text('ecran-settings'), findsOneWidget);
  });
}
