import 'package:easy_chat/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';

/// Initialisation commune : bindings Flutter puis Firebase.
///
/// Firebase est configuré pour Android et iOS via [DefaultFirebaseOptions].
/// Si l'initialisation échoue (plateforme non supportée, plugin absent),
/// l'application démarre quand même : les écrans mock des Membres 3 et 4
/// restent testables et un message clair est affiché dans la console.
abstract final class AppBootstrap {
  static bool firebaseReady = false;

  static Future<void> initialize() async {
    WidgetsFlutterBinding.ensureInitialized();

    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      firebaseReady = true;
    } catch (error) {
      debugPrint('[EasyChat] Firebase non initialisé : $error');
    }
  }
}
