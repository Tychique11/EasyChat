// Fichier généré depuis les configurations Firebase téléchargées :
//   android/app/google-services.json
//   ios/Runner/GoogleService-Info.plist
// Ces valeurs sont publiques côté client (identifiants d'application).
// ignore_for_file: lines_longer_than_80_chars, avoid_classes_with_only_static_members

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Options Firebase par défaut pour les applications EasyChat.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions n’est pas configuré pour le web.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions n’est pas configuré pour $defaultTargetPlatform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCfGa5-qt9CeZeMtdlB0bvY0bZk3nwjvhA',
    appId: '1:1042551851809:android:cc1812a07072e44db14c60',
    messagingSenderId: '1042551851809',
    projectId: 'easychat-tychique-2026',
    storageBucket: 'easychat-tychique-2026.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyBRSSd_Qo1a-Se6T7CYq0b-9rPEXRthXrA',
    appId: '1:1042551851809:ios:f0fbde3433075f47b14c60',
    messagingSenderId: '1042551851809',
    projectId: 'easychat-tychique-2026',
    storageBucket: 'easychat-tychique-2026.firebasestorage.app',
    iosBundleId: 'com.easychat.easyChat',
  );
}
