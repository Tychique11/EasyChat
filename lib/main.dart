import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/bootstrap.dart';
import 'features/auth/auth_service.dart';
import 'features/call/call_history_service.dart';
import 'features/call/call_service.dart';
import 'features/chat/chat_service.dart';
import 'features/feed/feed_service.dart';
import 'features/profile/language_controller.dart';
import 'features/settings/theme_controller.dart';
import 'services/translation/translation_service.dart';
import 'services/voice/voice_service.dart';

Future<void> main() async {
  await AppBootstrap.initialize();

  // Sur web/desktop Firebase n'est pas disponible : les services basculent en
  // mode démo (données locales) au lieu de planter ou d'afficher un écran vide.
  final demo = !AppBootstrap.firebaseReady;

  final auth = AuthService(demo: demo);
  final voice = VoiceService();
  final translation = TranslationService();
  final language = LanguageController();
  // Au premier démarrage, l'interface suit la langue du téléphone (anglais
  // par défaut si non prise en charge), sauf choix manuel déjà enregistré.
  await language.applySystemLanguage();

  final profile = await auth.currentProfile();
  if (profile != null) {
    await language.load(profile);
  }

  final feed = FeedService(demo: demo, translation: translation);
  final chat = ChatService(demo: demo, translation: translation);
  final callHistory = CallHistoryService(demo: demo);
  final call = CallService(
    demo: demo,
    translation: translation,
    transcribe: (lang) => voice.listenAndTranscribe(lang),
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>(
          create: (_) => ThemeController(),
        ),
        ChangeNotifierProvider<LanguageController>.value(value: language),
        Provider<AuthService>.value(value: auth),
        Provider<VoiceService>.value(value: voice),
        Provider<TranslationService>.value(value: translation),
        Provider<FeedService>.value(value: feed),
        Provider<ChatService>.value(value: chat),
        Provider<CallService>.value(value: call),
        Provider<CallHistoryService>.value(value: callHistory),
      ],
      child: const EasyChatApp(),
    ),
  );
}
