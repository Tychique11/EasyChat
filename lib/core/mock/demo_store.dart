import '../../features/friends/friendship.dart';
import '../../models/chat_message.dart';
import '../../models/social_post.dart';

import 'sample_data.dart';

/// Stockage local utilisé quand Firebase n'est pas disponible (web, desktop,
/// tests). Les écritures restent visibles dans l'application pendant la session
/// : le fil, la messagerie et les demandes d'ami restent utilisables.
abstract final class DemoStore {
  static final List<SocialPost> posts = List<SocialPost>.of(SampleData.posts);

  static final List<ChatMessage> messages = List<ChatMessage>.of(
    SampleData.messages,
  );

  /// Demandes d'amitié de la session (une seule relation par paire).
  static final List<Friendship> friendships = <Friendship>[];

  /// Remet les données fictives en place (utile pour les tests).
  static void reset() {
    posts
      ..clear()
      ..addAll(SampleData.posts);
    messages
      ..clear()
      ..addAll(SampleData.messages);
    friendships.clear();
  }
}
