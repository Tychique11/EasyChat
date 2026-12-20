import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/enums/app_enums.dart';
import '../../core/mock/sample_data.dart';
import '../../models/app_user.dart';
import '../../models/social_post.dart';

/// Accès aux publications du fil d'actualité.
///
/// Le service fonctionne avec Firestore quand il est disponible et retombe
/// sur les données fictives sinon : les écrans peuvent donc être développés
/// avant l'intégration de l'authentification et de Firebase.
class FeedService {
  FeedService({FirebaseFirestore? firestore})
    : _firestore = firestore,
      _fallback = SampleData.posts;

  /// Variante de test : remplace le repli Firestore par une liste maîtrisée.
  FeedService.withFallback(this._fallback) : _firestore = null;

  final FirebaseFirestore? _firestore;
  final List<SocialPost> _fallback;

  FirebaseFirestore get _store => _firestore ?? FirebaseFirestore.instance;

  /// Diffuse les publications, les plus récentes en premier.
  ///
  /// Une erreur Firestore (par exemple Firebase non initialisé dans un test)
  /// ou une collection vide déclenche le retour aux données fictives.
  Stream<List<SocialPost>> watchPosts() async* {
    try {
      final snapshot = _store
          .collection(SocialPost.collectionName)
          .orderBy('createdAt', descending: true)
          .snapshots();

      await for (final docs in snapshot) {
        final posts = docs.docs.map(SocialPost.fromFirestore).toList();
        yield List<SocialPost>.unmodifiable(posts.isEmpty ? _fallback : posts);
      }
    } catch (_) {
      yield _fallback;
    }
  }

  /// Crée une publication et retourne le document tel qu'il a été écrit.
  Future<SocialPost> createPost({
    required String text,
    required AppUser author,
    AppLanguage? language,
    bool voice = false,
  }) async {
    final originalLang = language ?? author.preferredLang;
    final ref = _store.collection(SocialPost.collectionName).doc();
    final post = SocialPost(
      id: ref.id,
      authorId: author.id,
      authorName: author.name,
      originalText: text,
      originalLang: originalLang,
      targetLang: originalLang.other,
      type: voice ? PostType.voice : PostType.text,
      translatedText: null,
      createdAt: DateTime.now(),
    );

    await ref.set(post.toMap());
    return post;
  }

  /// Ajoute ou retire l'utilisateur [uid] des mentions « j'aime ».
  Future<void> toggleLike({
    required SocialPost post,
    required String uid,
  }) async {
    final likedBy = List<String>.from(post.likedBy);
    if (likedBy.contains(uid)) {
      likedBy.remove(uid);
    } else {
      likedBy.add(uid);
    }

    await _store.collection(SocialPost.collectionName).doc(post.id).update({
      'likedBy': likedBy,
    });
  }
}
