import '../../models/chat_message.dart';
import '../../models/social_post.dart';

import 'sample_data.dart';

/// Stockage local utilisé quand Firebase n'est pas disponible (web, desktop,
/// tests). Les écritures restent visibles dans l'application pendant la session
/// : le fil et la messagerie restent donc utilisables pour une démonstration.
abstract final class DemoStore {
  static final List<SocialPost> posts = List<SocialPost>.of(SampleData.posts);

  static final List<ChatMessage> messages = List<ChatMessage>.of(
    SampleData.messages,
  );

  /// Remet les données fictives en place (utile pour les tests).
  static void reset() {
    posts
      ..clear()
      ..addAll(SampleData.posts);
    messages
      ..clear()
      ..addAll(SampleData.messages);
  }
}
