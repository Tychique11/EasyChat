import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:easy_chat/core/mock/demo_store.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/services/translation/translation_service.dart';

/// Messagerie `messages/{id}` avec traduction automatique et repli local.
class ChatService {
  ChatService({this._firestore, this.demo = false, this.translation});

  /// Identifiant de conversation stable pour une paire d'utilisateurs.
  static String pairId(String a, String b) {
    final list = [a, b]..sort();
    return '${list.first}_${list.last}';
  }

  final FirebaseFirestore? _firestore;
  final bool demo;
  final TranslationService? translation;

  FirebaseFirestore get _store => _firestore ?? FirebaseFirestore.instance;

  List<ChatMessage> _fallbackFor(String conversationId) {
    final source = demo ? DemoStore.messages : SampleData.messages;
    return source
        .where((message) => message.conversationId == conversationId)
        .toList();
  }

  Stream<List<ChatMessage>> watchMessages(String conversationId) {
    if (demo) {
      return Stream<List<ChatMessage>>.value(_fallbackFor(conversationId));
    }
    try {
      return _store
          .collection('messages')
          .where('conversationId', isEqualTo: conversationId)
          .snapshots()
          .map((snapshot) {
            final messages =
                snapshot.docs
                    .map((doc) => ChatMessage.fromMap(doc.data(), id: doc.id))
                    .toList()
                  ..sort((a, b) {
                    final left =
                        a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                    final right =
                        b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                    return left.compareTo(right);
                  });
            return messages;
          })
          .transform(
            StreamTransformer<
              List<ChatMessage>,
              List<ChatMessage>
            >.fromHandlers(
              handleError: (error, stackTrace, sink) {
                sink.add(_fallbackFor(conversationId));
              },
            ),
          );
    } catch (_) {
      return Stream<List<ChatMessage>>.value(_fallbackFor(conversationId));
    }
  }

  Future<void> sendMessage(ChatMessage message) async {
    final translatedText = await _resolveTranslation(
      originalText: message.originalText,
      provided: message.translatedText,
      originalLang: message.originalLang,
      targetLang: message.targetLang,
    );
    final toSend = message.copyWith(
      translatedText: translatedText,
      createdAt: message.createdAt ?? DateTime.now(),
    );

    if (demo) {
      final id = 'local-${DateTime.now().microsecondsSinceEpoch}';
      DemoStore.messages.add(toSend.copyWith(id: id));
      return;
    }
    try {
      await _store.collection('messages').add(toSend.toFirestore());
    } catch (_) {
      return;
    }
  }

  Future<String> _resolveTranslation({
    required String originalText,
    required String? provided,
    required AppLanguage originalLang,
    required AppLanguage targetLang,
  }) async {
    if (provided != null && provided.trim().isNotEmpty) {
      return provided;
    }
    final service = translation;
    if (service == null) {
      return originalText;
    }
    try {
      return await service.translate(
        originalText,
        from: originalLang,
        to: targetLang,
      );
    } catch (_) {
      return originalText;
    }
  }
}
