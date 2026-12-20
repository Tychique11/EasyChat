import 'package:flutter/material.dart';

import '../../core/enums/app_enums.dart';
import '../../models/app_user.dart';
import 'feed_screen.dart';
import 'feed_service.dart';
import 'post_create_screen.dart';

/// Points d'entrée publics du module feed pour le routeur du Membre 1.
///
/// Les callbacks sont optionnels : le module fonctionne immédiatement avec
/// les données fictives et sans moteur vocal.
abstract final class FeedModule {
  static final FeedService service = FeedService();

  static Widget feed({
    AppUser? viewer,
    Future<void> Function(String text, AppLanguage lang)? onSpeak,
    FeedLanguageController? languageController,
    FeedService? feedService,
  }) {
    return FeedScreen(
      viewer: viewer,
      onSpeak: onSpeak,
      languageController: languageController,
      feedService: feedService ?? service,
    );
  }

  static Widget postCreate({
    String? initialVoiceTranscript,
    Future<String?> Function()? onVoiceInput,
    AppUser? viewer,
    FeedService? feedService,
  }) {
    return PostCreateScreen(
      initialVoiceTranscript: initialVoiceTranscript,
      onVoiceInput: onVoiceInput,
      viewer: viewer,
      feedService: feedService ?? service,
    );
  }
}
