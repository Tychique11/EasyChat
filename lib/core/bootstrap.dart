import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Initialisation commune : Firebase + bindings Flutter.
///
/// Tant que les fichiers de configuration Firebase ne sont pas déposés,
/// l'application démarre quand même : les écrans mock des Membres 3 et 4
/// restent testables. Un message clair est affiché dans la console.
abstract final class AppBootstrap {
  static bool firebaseReady = false;

  static Future<void> initialize() async {
    WidgetsFlutterBinding.ensureInitialized();

    try {
      await Firebase.initializeApp();
      firebaseReady = true;
    } catch (error) {
      debugPrint('[EasyChat] Firebase non initialisé : $error');
      debugPrint(
        '[EasyChat] Dépose android/app/google-services.json et '
        'ios/Runner/GoogleService-Info.plist, puis relance.',
      );
    }
  }
}
