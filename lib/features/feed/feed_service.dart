import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/enums/app_enums.dart';
import '../../core/mock/demo_store.dart';
import '../../core/mock/sample_data.dart';
import '../../models/app_user.dart';
import '../../models/social_post.dart';
import '../../services/translation/translation_service.dart';

/// Accès aux publications du fil d'actualité.
///
/// Le service fonctionne avec Firestore quand il est disponible et retombe sur
/// les données fictives sinon : les écrans restent testables sans Firebase.
/// En mode démo, les publications créées sont conservées en mémoire via
/// [DemoStore] et la traduction est appliquée à la publication.
class FeedService {
  FeedService({
    this._firestore,
    this.demo = false,
    this.translation,
  }) : _fallback = SampleData.posts;

  /// Variante de test : remplace le repli Firestore par une liste maîtrisée.
  FeedService.withFallback(
    this._fallback, {
    this.demo = false,
    this.translation,
  }) : _firestore = null;

  final FirebaseFirestore? _firestore;
  final List<SocialPost> _fallback;
  final bool demo;
  final TranslationService? translation;

  FirebaseFirestore get _store => _firestore ?? FirebaseFirestore.instance;

  /// Diffuse les publications, les plus récentes en premier.
  Stream<List<SocialPost>> watchPosts() async* {
    if (demo) {
      yield List<SocialPost>.unmodifiable(DemoStore.posts);
      yield* Stream<List<SocialPost>>.periodic(
        const Duration(milliseconds: 400),
        (_) => List<SocialPost>.unmodifiable(DemoStore.posts),
      );
      return;
    }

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
    final translatedText = await translation?.translate(
      text,
      from: originalLang,
      to: originalLang.other,
    );

    final post = SocialPost(
      id: demo
          ? 'demo-${DateTime.now().microsecondsSinceEpoch}'
          : _store.collection(SocialPost.collectionName).doc().id,
      authorId: author.id,
      authorName: author.name,
      originalText: text,
      originalLang: originalLang,
      targetLang: originalLang.other,
      type: voice ? PostType.voice : PostType.text,
      translatedText: translatedText,
      createdAt: DateTime.now(),
    );

    if (demo) {
      DemoStore.posts.insert(0, post);
      return post;
    }

    await _store
        .collection(SocialPost.collectionName)
        .doc(post.id)
        .set(post.toMap());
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

    if (demo) {
      final index = DemoStore.posts.indexWhere((item) => item.id == post.id);
      if (index != -1) {
        DemoStore.posts[index] = DemoStore.posts[index].copyWith(
          likedBy: likedBy,
        );
      }
      return;
    }

    await _store.collection(SocialPost.collectionName).doc(post.id).update({
      'likedBy': likedBy,
    });
  }
}
