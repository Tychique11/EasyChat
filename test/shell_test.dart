import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easy_chat/features/shell/app_shell.dart';

void main() {
  testWidgets('la coque propose Accueil, Messages et Notifications', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AppShell(
          home: const Center(child: Text('ecran-accueil')),
          messages: const Center(child: Text('ecran-messages')),
          notifications: const Center(child: Text('ecran-notifications')),
        ),
      ),
    );

    expect(find.text('ecran-accueil'), findsOneWidget);
    expect(find.text('Accueil'), findsOneWidget);
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);

    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();

    expect(find.text('ecran-messages'), findsOneWidget);
    expect(find.text('ecran-accueil'), findsNothing);

    await tester.tap(find.text('Notifications'));
    await tester.pumpAndSettle();
    expect(find.text('ecran-notifications'), findsOneWidget);
  });
}
