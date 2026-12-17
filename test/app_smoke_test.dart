import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easy_chat/app.dart';

void main() {
  testWidgets('EasyChat démarre et affiche le thème sombre', (tester) async {
    await tester.pumpWidget(const EasyChatApp(themeMode: ThemeMode.dark));

    expect(find.text('EasyChat'), findsOneWidget);
    expect(find.text('Parlez sans barrière de langue.'), findsOneWidget);
    expect(find.byIcon(Icons.forum_rounded), findsOneWidget);
  });
}
