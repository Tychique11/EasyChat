import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easy_chat/app.dart';

void main() {
  testWidgets('EasyChat démarre sur le splash et affiche le thème sombre', (
    tester,
  ) async {
    await tester.pumpWidget(const EasyChatApp(themeMode: ThemeMode.dark));

    expect(find.text('EasyChat'), findsOneWidget);
    expect(
      find.text('Des langues différentes, toujours proches.'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
