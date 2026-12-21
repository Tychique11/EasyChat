import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/enums/app_enums.dart';
import 'core/mock/sample_data.dart';
import 'core/routes.dart';
import 'models/app_user.dart';
import 'features/auth/auth_service.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/register_screen.dart';
import 'features/auth/splash_screen.dart';
import 'features/call/call_service.dart';
import 'features/call/ui/call_screen.dart';
import 'features/chat/chat_screen.dart';
import 'features/chat/chat_service.dart';
import 'features/chat/conversations_screen.dart';
import 'features/feed/feed_module.dart';
import 'features/feed/feed_screen.dart';
import 'features/feed/feed_service.dart';
import 'features/profile/language_controller.dart';
import 'features/profile/profile_screen.dart';
import 'features/profile/provider_utils.dart';
import 'features/settings/settings_screen.dart';
import 'features/settings/theme_controller.dart';
import 'services/voice/voice_service.dart';
import 'theme/app_theme.dart';

/// Racine visuelle et routeur de l'application.
///
/// Les écrans restent construisibles sans provider (tests, aperçus isolés) :
/// `maybeRead` renvoie `null` et chaque écran applique alors son propre repli.
class EasyChatApp extends StatelessWidget {
  const EasyChatApp({
    super.key,
    this.themeMode = ThemeMode.system,
    this.initialRoute = AppRoutes.home,
    this.routes = const <String, WidgetBuilder>{},
  });

  final ThemeMode themeMode;
  final String initialRoute;
  final Map<String, WidgetBuilder> routes;

  @override
  Widget build(BuildContext context) {
    final themeController = _watchThemeController(context);

    return MaterialApp(
      title: 'EasyChat',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeController?.mode ?? themeMode,
      initialRoute: initialRoute,
      routes: <String, WidgetBuilder>{
        AppRoutes.home: (_) => const SplashScreen(),
        AppRoutes.login: (context) => LoginScreen(
          authService: maybeRead<AuthService>(context),
        ),
        AppRoutes.register: (context) => RegisterScreen(
          authService: maybeRead<AuthService>(context),
        ),
        AppRoutes.feed: (context) {
          final viewer = _viewerOf(context);
          final language = maybeRead<LanguageController>(context);
          return FeedModule.feed(
            viewer: viewer,
            feedService: maybeRead<FeedService>(context),
            languageController: _FeedLanguageController(language),
            onSpeak: (text, lang) => _speak(context, text, lang),
          );
        },
        AppRoutes.postCreate: (context) {
          final viewer = _viewerOf(context);
          return FeedModule.postCreate(
            viewer: viewer,
            feedService: maybeRead<FeedService>(context),
            onVoiceInput: () => _voiceInput(context, viewer.preferredLang),
          );
        },
        AppRoutes.conversations: (context) =>
            ConversationsScreen(viewer: _viewerOf(context)),
        AppRoutes.chat: (context) {
          final viewer = _viewerOf(context);
          final arguments = ModalRoute.of(context)?.settings.arguments;
          final conversationId = arguments is String ? arguments : 'c1';
          return ChatScreen(
            conversationId: conversationId,
            viewer: viewer,
            chatService: maybeRead<ChatService>(context),
            onVoiceInput: () => _voiceInput(context, viewer.preferredLang),
            onSpeak: (text, lang) => _speak(context, text, lang),
          );
        },
        AppRoutes.call: (context) {
          final viewer = _viewerOf(context);
          final arguments = ModalRoute.of(context)?.settings.arguments;
          final callId = arguments is String ? arguments : 'c1';
          final peer = _peerFor(callId, viewer);
          return CallScreen(
            callId: callId,
            viewer: viewer,
            peer: peer,
            callService: maybeRead<CallService>(context),
            voiceService: maybeRead<VoiceService>(context),
          );
        },
        AppRoutes.profile: (context) => ProfileScreen(
          user: _viewerOf(context),
          controller: maybeRead<LanguageController>(context),
          authService: maybeRead<AuthService>(context),
        ),
        AppRoutes.settings: (context) => SettingsScreen(
          themeController: maybeRead<ThemeController>(context),
          languageController: maybeRead<LanguageController>(context),
          authService: maybeRead<AuthService>(context),
        ),
        ...routes,
      },
      onUnknownRoute: (_) => MaterialPageRoute<dynamic>(
        builder: (_) => const SplashScreen(),
      ),
    );
  }

  static ThemeController? _watchThemeController(BuildContext context) {
    try {
      return context.watch<ThemeController>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  static AppUser _viewerOf(BuildContext context) =>
      maybeRead<LanguageController>(context)?.user ?? SampleData.me;

  static AppUser _peerFor(String callId, AppUser viewer) {
    for (final user in SampleData.users) {
      if (user.id != viewer.id) {
        return user;
      }
    }
    return viewer;
  }

  /// Le micro n'existe pas sur navigateur/desktop : on renvoie `null` et les
  /// écrans affichent un message clair au lieu de lever `MissingPluginException`.
  static Future<String?> _voiceInput(BuildContext context, AppLanguage lang) async {
    if (kIsWeb) {
      return null;
    }
    final voice = maybeRead<VoiceService>(context);
    if (voice == null) {
      return null;
    }
    try {
      final granted = await voice.requestMicrophonePermission();
      if (!granted) {
        return null;
      }
      return await voice.listenAndTranscribe(lang);
    } catch (_) {
      return null;
    }
  }

  static Future<void> _speak(
    BuildContext context,
    String text,
    AppLanguage lang,
  ) async {
    if (kIsWeb || text.trim().isEmpty) {
      return;
    }
    final voice = maybeRead<VoiceService>(context);
    if (voice == null) {
      return;
    }
    try {
      await voice.speak(text, language: lang);
    } catch (_) {
      // Synthèse vocale indisponible : le texte reste lisible à l'écran.
    }
  }
}

/// Adapte le contrôleur de profil au contrat attendu par le module feed.
class _FeedLanguageController implements FeedLanguageController {
  const _FeedLanguageController(this.controller);

  final LanguageController? controller;

  @override
  AppLanguage get language => controller?.language ?? AppLanguage.fr;

  @override
  Future<void> setLanguage(AppLanguage value) =>
      controller?.setLanguage(value) ?? Future<void>.value();
}
