import 'package:flutter/material.dart';

import 'core/routes.dart';
import 'features/shell/dev_home.dart';
import 'theme/app_theme.dart';

/// Racine visuelle de l'application.
///
/// Le Membre 1 branchera ici les routes réelles des Membres 2, 3, 4 et 6
/// lors de la fusion finale. Les autres membres n'ont pas à modifier ce fichier
/// pour avancer sur leurs écrans (ils peuvent les construire en isolation puis
/// les enregistrer via une route fournie au moment de l'intégration).
class EasyChatApp extends StatelessWidget {
  const EasyChatApp({
    super.key,
    this.themeMode = ThemeMode.system,
    this.initialRoute = AppRoutes.home,
    this.routes = const <String, WidgetBuilder>{},
  });

  final ThemeMode themeMode;
  final String initialRoute;

  /// Routes supplémentaires injectées à l'intégration (Membre 1).
  final Map<String, WidgetBuilder> routes;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EasyChat',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      initialRoute: initialRoute,
      routes: <String, WidgetBuilder>{
        AppRoutes.home: (_) => const DevHome(),
        ...routes,
      },
      onUnknownRoute: (_) =>
          MaterialPageRoute<dynamic>(builder: (_) => const DevHome()),
    );
  }
}
