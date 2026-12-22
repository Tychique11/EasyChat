import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:easy_chat/core/mock/demo_store.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/features/friends/friend_service.dart';
import 'package:easy_chat/features/friends/friendship.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:easy_chat/services/translation/translation_service.dart';

/// Levée quand un message est envoyé alors que la relation n'est pas encore
/// une amitié et que le message d'introduction a déjà été consommé.
class ChatLockedException implements Exception {
  const ChatLockedException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Messagerie `messages/{id}` avec traduction automatique et repli local.
class ChatService {
  ChatService({
    this._firestore,
    this.demo = false,
    this.translation,
    this.friendService,
  });

  final FirebaseFirestore? _firestore;
  final bool demo;
  final TranslationService? translation;
  final FriendService? friendService;

  FirebaseFirestore get _store => _firestore ?? FirebaseFirestore.instance;

  List<ChatMessage> _fallbackFor(String conversationId) => DemoStore.messages
      .where((message) => message.conversationId == conversationId)
      .toList();

  /// Récupère les messages d'une conversation en temps réel.
  /// Utilise les données de démonstration si Firestore est vide ou inaccessible.
  Stream<List<ChatMessage>> watchMessages(String conversationId) async* {
    if (demo) {
      yield _fallbackFor(conversationId);
      yield* Stream<List<ChatMessage>>.periodic(
        const Duration(milliseconds: 400),
        (_) => _fallbackFor(conversationId),
      );
      return;
    }

    try {
      final query = _store
          .collection(ChatMessage.collectionName)
          .where('conversationId', isEqualTo: conversationId)
          .orderBy('createdAt');

      await for (final snapshot in query.snapshots()) {
        if (snapshot.docs.isEmpty) {
          yield _fallbackFor(conversationId);
        } else {
          yield snapshot.docs
              .map((doc) => ChatMessage.fromFirestore(doc))
              .toList();
        }
      }
    } catch (_) {
      yield _fallbackFor(conversationId);
    }
  }

  /// Enregistre un nouveau message et remplit `translatedText` si possible.
  ///
  /// Quand [friendService] est fourni et que la conversation correspond à un
  /// profil connu, un seul message d'introduction est autorisé avant amitié.
  /// [intro] est utilisé par l'écran qui crée la demande : le message est alors
  /// écrit en même temps que la relation, sans re-déclencher le verrou.
  Future<void> sendMessage(ChatMessage message, {bool intro = false}) async {
    final peerId = _peerIdFor(message.conversationId, message.senderId);
    if (!intro && friendService != null && peerId != null) {
      final relation = await friendService!.requestBetween(
        message.senderId,
        peerId,
      );
      if (relation?.statusFor(message.senderId) != FriendshipStatus.friends) {
        if (relation?.introMessage != null) {
          throw const ChatLockedException(
            'Ajoutez cette personne pour continuer la conversation.',
          );
        }
        await friendService!.recordIntroMessage(
          fromId: message.senderId,
          toId: peerId,
          message: message.originalText,
        );
      }
    }

    final translatedText =
        message.translatedText ??
        await translation?.translate(
          message.originalText,
          from: message.originalLang,
          to: message.targetLang,
        );

    final newMessage = message.copyWith(
      id: demo
          ? 'demo-${DateTime.now().microsecondsSinceEpoch}'
          : _store.collection(ChatMessage.collectionName).doc().id,
      translatedText: translatedText,
      createdAt: DateTime.now(),
    );

    if (demo) {
      DemoStore.messages.add(newMessage);
      return;
    }

    await _store
        .collection(ChatMessage.collectionName)
        .doc(newMessage.id)
        .set(newMessage.toMap());
  }

  /// En mode démo, l'identifiant de conversation est l'identifiant du profil
  /// de l'autre personne. Les conversations Firestore ont leurs propres ids et
  /// ne sont donc pas concernées par cette règle d'interface.
  static String? _peerIdFor(String conversationId, String senderId) {
    if (conversationId == senderId) {
      return null;
    }
    for (final user in SampleData.users) {
      if (user.id == conversationId) {
        return conversationId;
      }
    }
    return null;
  }
}
