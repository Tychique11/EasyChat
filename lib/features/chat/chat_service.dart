import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:easy_chat/core/mock/demo_store.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:easy_chat/services/translation/translation_service.dart';

/// Messagerie `messages/{id}` avec traduction automatique et repli local.
class ChatService {
  ChatService({
    this._firestore,
    this.demo = false,
    this.translation,
  });

  final FirebaseFirestore? _firestore;
  final bool demo;
  final TranslationService? translation;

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
  Future<void> sendMessage(ChatMessage message) async {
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
}
