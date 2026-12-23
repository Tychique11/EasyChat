import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/enums/app_enums.dart';
import 'core/mock/sample_data.dart';
import 'core/routes.dart';
import 'models/app_user.dart';
import 'features/auth/auth_service.dart';
import 'features/auth/language_select_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/profile_setup_screen.dart';
import 'features/auth/register_screen.dart';
import 'features/auth/splash_screen.dart';
import 'features/call/call_history_service.dart';
import 'features/call/call_service.dart';
import 'features/call/ui/call_screen.dart';
import 'features/chat/chat_screen.dart';
import 'features/chat/chat_service.dart';
import 'features/chat/conversations_screen.dart';
import 'features/feed/feed_module.dart';
import 'features/feed/feed_service.dart';
import 'features/call/calls_history_screen.dart';
import 'features/profile/language_controller.dart';
import 'features/profile/profile_screen.dart';
import 'features/profile/provider_utils.dart';
import 'features/settings/settings_screen.dart';
import 'features/settings/theme_controller.dart';
import 'features/shell/app_shell.dart';
import 'services/notifications/push_notification_service.dart';
import 'services/translation/translation_service.dart';
import 'services/voice/voice_service.dart';
import 'theme/app_theme.dart';

/// Racine visuelle et routeur de l'application.
///
/// Les écrans restent construisibles sans provider (tests, aperçus isolés) :
/// `maybeRead` renvoie `null` et chaque écran applique alors son propre repli.
class EasyChatApp extends StatelessWidget {
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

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
    final languageController = _watchLanguageController(context);

    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'EasyChat',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeController?.mode ?? themeMode,
      locale: languageController?.locale,
      initialRoute: initialRoute,
      routes: <String, WidgetBuilder>{
        AppRoutes.home: (_) => const SplashScreen(),
        AppRoutes.language: (_) => LanguageSelectScreen(),
        AppRoutes.login: (context) =>
            LoginScreen(authService: maybeRead<AuthService>(context)),
        AppRoutes.register: (context) =>
            RegisterScreen(authService: maybeRead<AuthService>(context)),
        AppRoutes.profileSetup: (context) {
          final user = ModalRoute.of(context)?.settings.arguments;
          return ProfileSetupScreen(
            user: user is AppUser ? user : null,
            authService: maybeRead<AuthService>(context),
          );
        },
        AppRoutes.feed: (context) => _buildShell(context, 0),
        AppRoutes.conversations: (context) => _buildShell(context, 0),
        AppRoutes.notifications: (context) => _buildShell(context, 1),
        AppRoutes.settings: (context) => _buildShell(context, 2),
        AppRoutes.postCreate: (context) {
          final viewer = _viewerOf(context);
          return FeedModule.postCreate(
            viewer: viewer,
            feedService: maybeRead<FeedService>(context),
            onVoiceInput: () => _voiceInput(
              context,
              maybeRead<LanguageController>(context)?.language ??
                  viewer.preferredLang,
            ),
          );
        },
        AppRoutes.chat: (context) => _buildChat(context),
        AppRoutes.call: (context) {
          final viewer = _viewerOf(context);
          final arguments = ModalRoute.of(context)?.settings.arguments;
          var callId = 'c1';
          String? peerId;
          String? peerName;
          var isCaller = true;
          if (arguments is String) {
            callId = arguments;
          } else if (arguments is Map) {
            callId =
                arguments['callId']?.toString() ??
                arguments['conversationId']?.toString() ??
                'c1';
            peerId = arguments['peerId']?.toString();
            peerName = arguments['peerName']?.toString();
            isCaller = arguments['isCaller'] as bool? ?? true;
          }
          final peer = _peerFor(callId, peerId, viewer);
          final resolvedCallId = peerId != null && peerId.isNotEmpty
              ? ChatService.pairId(viewer.id, peerId)
              : callId;
          return CallScreen(
            callId: resolvedCallId,
            viewer: viewer,
            peer: peer,
            peerId: peerId ?? peer?.id,
            peerName: peerName ?? peer?.name,
            callService: maybeRead<CallService>(context),
            voiceService: maybeRead<VoiceService>(context),
            notifications: maybeRead<PushNotificationService>(context),
            isCaller: isCaller,
          );
        },
        AppRoutes.profile: (context) => ProfileScreen(
          user: _viewerOf(context),
          controller: maybeRead<LanguageController>(context),
          authService: maybeRead<AuthService>(context),
        ),
        ...routes,
      },
      onUnknownRoute: (_) =>
          MaterialPageRoute<dynamic>(builder: (_) => const SplashScreen()),
    );
  }

  /// Construit la coque à trois onglets avec les trois écrans déjà injectés.
  static Widget _buildShell(BuildContext context, int index) {
    final viewer = _viewerOf(context);

    return AppShell(
      initialIndex: index,
      messages: ConversationsScreen(
        viewer: viewer,
        chatService: maybeRead<ChatService>(context),
      ),
      calls: CallsHistoryScreen(
        viewer: viewer,
        historyService: maybeRead<CallHistoryService>(context),
      ),
      settings: SettingsScreen(
        themeController: maybeRead<ThemeController>(context),
        languageController: maybeRead<LanguageController>(context),
        authService: maybeRead<AuthService>(context),
      ),
    );
  }

  static Widget _buildChat(BuildContext context) {
    final viewer = _viewerOf(context);
    final arguments = ModalRoute.of(context)?.settings.arguments;
    var conversationId = 'c1';
    String? peerId;
    String? peerName;

    if (arguments is String) {
      conversationId = arguments;
    } else if (arguments is Map) {
      conversationId = arguments['conversationId']?.toString() ?? 'c1';
      peerId = arguments['peerId']?.toString();
      peerName = arguments['peerName']?.toString();
    }

    final peer = _peerFor(conversationId, peerId, viewer);
    return ChatScreen(
      conversationId: conversationId,
      peerId: peer?.id ?? peerId,
      peerName: peerName ?? peer?.name,
      viewer: viewer,
      chatService: maybeRead<ChatService>(context),
      translation: maybeRead<TranslationService>(context),
      voiceService: maybeRead<VoiceService>(context),
      notifications: maybeRead<PushNotificationService>(context),
      onVoiceInput: () => _voiceInput(
        context,
        maybeRead<LanguageController>(context)?.language ??
            viewer.preferredLang,
      ),
      onSpeak: (text, lang) async {
        final voice = maybeRead<VoiceService>(context);
        if (voice == null) return false;
        return voice.speak(text, language: lang);
      },
    );
  }

  static ThemeController? _watchThemeController(BuildContext context) {
    try {
      return context.watch<ThemeController>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  static LanguageController? _watchLanguageController(BuildContext context) {
    try {
      return context.watch<LanguageController>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  static AppUser _viewerOf(BuildContext context) =>
      maybeRead<LanguageController>(context)?.user ?? SampleData.me;

  /// Résout le profil de l'autre participant à partir de l'id de conversation
  /// (mode démo), d'un id explicite ou, à défaut, du premier autre profil.
  static AppUser? _peerFor(
    String conversationId,
    String? peerId,
    AppUser viewer,
  ) {
    for (final user in SampleData.users) {
      if (user.id == viewer.id) {
        continue;
      }
      if ((peerId != null && user.id == peerId) ||
          (peerId == null && user.id == conversationId)) {
        return user;
      }
    }
    if (peerId != null && peerId.isNotEmpty) {
      return null;
    }
    for (final user in SampleData.users) {
      if (user.id != viewer.id) {
        return user;
      }
    }
    return null;
  }

  /// Le micro n'existe pas sur navigateur/desktop : on renvoie `null` et les
  /// écrans affichent un message clair au lieu de lever `MissingPluginException`.
  static Future<String?> _voiceInput(
    BuildContext context,
    AppLanguage lang,
  ) async {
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
}

/// Adapte le contrôleur de profil au contrat attendu par le module feed.
