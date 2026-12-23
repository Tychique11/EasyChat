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

  DocumentSnapshot<Map<String, dynamic>>? _messageCursor;

  /// Charge 30 messages anciens depuis Firestore.
  ///
  /// Les appels suivants partent du dernier document reçu pour éviter les
  /// doublons et limiter le pic mémoire sur les appareils < 4 Go.
  Future<List<ChatMessage>> loadMessagesPage(
    String conversationId, {
    int limit = 30,
  }) async {
    if (demo) {
      final all = _fallbackFor(conversationId)
        ..sort((a, b) {
          final left = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final right = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return right.compareTo(left);
        });
      return all.take(limit).toList(growable: false);
    }

    try {
      var query = _store
          .collection('messages')
          .where('conversationId', isEqualTo: conversationId)
          .orderBy('createdAt', descending: true)
          .limit(limit);

      if (_messageCursor != null) {
        query = query.startAfterDocument(_messageCursor!);
      }

      final snapshot = await query.get();
      if (snapshot.docs.isNotEmpty) {
        _messageCursor = snapshot.docs.last;
      }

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
    } catch (_) {
      return _fallbackFor(conversationId).take(limit).toList(growable: false);
    }
  }

  void resetMessagesPagination() {
    _messageCursor = null;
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

  /// Dernier message de chaque conversation, en temps réel, pour la liste.
  ///
  /// Une seule écoute Firestore (`whereIn` sur les paires de l'utilisateur)
  /// évite d'ouvrir un flux par contact : important sur les téléphones < 4 Go.
  Stream<Map<String, ChatMessage>> watchLastMessages(
    List<String> conversationIds,
  ) {
    final source = demo ? DemoStore.messages : SampleData.messages;
    Map<String, ChatMessage> lastOf(Iterable<ChatMessage> messages) {
      final result = <String, ChatMessage>{};
      final allowed = conversationIds.toSet();
      for (final message in messages) {
        if (!allowed.contains(message.conversationId)) continue;
        final current = result[message.conversationId];
        final currentAt =
            current?.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final nextAt =
            message.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        if (current == null || !nextAt.isBefore(currentAt)) {
          result[message.conversationId] = message;
        }
      }
      return result;
    }

    if (demo || conversationIds.isEmpty) {
      return Stream<Map<String, ChatMessage>>.value(lastOf(source));
    }
    try {
      return _store
          .collection('messages')
          .where('conversationId', whereIn: conversationIds)
          .snapshots()
          .map(
            (snapshot) => lastOf(
              snapshot.docs.map(
                (doc) => ChatMessage.fromMap(doc.data(), id: doc.id),
              ),
            ),
          )
          .transform(
            StreamTransformer<
              Map<String, ChatMessage>,
              Map<String, ChatMessage>
            >.fromHandlers(
              handleError: (error, stackTrace, sink) {
                sink.add(lastOf(source));
              },
            ),
          );
    } catch (_) {
      return Stream<Map<String, ChatMessage>>.value(lastOf(source));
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
