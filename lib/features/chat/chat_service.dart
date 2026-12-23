import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/mock/demo_store.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:easy_chat/services/translation/translation_service.dart';

/// Messagerie `messages/{id}` avec traduction automatique et repli local.
class ChatService {
  ChatService({this._firestore, this.demo = false, this.translation});

  /// Identifiant de conversation stable pour une paire d'utilisateurs.
  static String pairId(String a, String b) {
    final list = [a, b]..sort();
    return '${list.first}_${list.last}';
  }

  /// Découpe une liste d'identifiants en lots de 30 maximum (limite Firestore
  /// pour `whereIn`).
  @visibleForTesting
  static List<List<String>> chunkIds(List<String> ids, {int size = 30}) {
    final unique = <String>[];
    final seen = <String>{};
    for (final id in ids) {
      if (id.isNotEmpty && seen.add(id)) unique.add(id);
    }
    final chunks = <List<String>>[];
    for (var i = 0; i < unique.length; i += size) {
      final end = i + size > unique.length ? unique.length : i + size;
      chunks.add(unique.sublist(i, end));
    }
    return chunks;
  }

  final FirebaseFirestore? _firestore;
  final bool demo;
  final TranslationService? translation;

  FirebaseFirestore get _store => _firestore ?? FirebaseFirestore.instance;

  /// Un curseur de pagination par conversation.
  final Map<String, DocumentSnapshot<Map<String, dynamic>>> _messageCursors =
      <String, DocumentSnapshot<Map<String, dynamic>>>{};
  final Map<String, int> _demoPageOffsets = <String, int>{};

  List<ChatMessage> _demoMessages(String conversationId) => DemoStore.messages
      .where((message) => message.conversationId == conversationId)
      .toList();

  static int _compareAscending(ChatMessage a, ChatMessage b) {
    final left = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final right = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    return left.compareTo(right);
  }

  List<ChatMessage> _sortedAscending(Iterable<ChatMessage> messages) =>
      messages.toList()..sort(_compareAscending);

  /// Charge 30 messages anciens depuis Firestore (ou [DemoStore] en démo).
  ///
  /// Chaque conversation possède son propre curseur : lire les anciens
  /// messages d'une discussion n'affecte pas les autres. Les erreurs Firestore
  /// remontent à l'appelant (plus de fallback silencieux).
  Future<List<ChatMessage>> loadMessagesPage(
    String conversationId, {
    int limit = 30,
  }) async {
    if (demo) {
      final descending = _demoMessages(conversationId)
        ..sort((a, b) => _compareAscending(b, a));
      final offset = _demoPageOffsets[conversationId] ?? 0;
      final page = descending.skip(offset).take(limit).toList();
      _demoPageOffsets[conversationId] = offset + page.length;
      return page.reversed.toList(growable: false);
    }

    var query = _store
        .collection('messages')
        .where('conversationId', isEqualTo: conversationId)
        .orderBy('createdAt', descending: true)
        .limit(limit);

    final cursor = _messageCursors[conversationId];
    if (cursor != null) {
      query = query.startAfterDocument(cursor);
    }

    final snapshot = await query.get();
    if (snapshot.docs.isNotEmpty) {
      _messageCursors[conversationId] = snapshot.docs.last;
    }

    final messages = snapshot.docs
        .map((doc) => ChatMessage.fromMap(doc.data(), id: doc.id))
        .toList()
      ..sort(_compareAscending);
    return messages;
  }

  void resetMessagesPagination([String? conversationId]) {
    if (conversationId == null) {
      _messageCursors.clear();
      _demoPageOffsets.clear();
    } else {
      _messageCursors.remove(conversationId);
      _demoPageOffsets.remove(conversationId);
    }
  }

  /// Les 30 derniers messages en temps réel (les plus récents).
  Stream<List<ChatMessage>> watchMessages(String conversationId) {
    if (demo) {
      Stream<List<ChatMessage>> demoWatch() async* {
        List<ChatMessage> latest() {
          final all = _sortedAscending(_demoMessages(conversationId));
          final start = all.length > 30 ? all.length - 30 : 0;
          final visible = all.sublist(start);
          // Les messages suivant la fenêtre des 30 plus récents sont les
          // « précédents » à charger à la demande.
          if (!_demoPageOffsets.containsKey(conversationId)) {
            _demoPageOffsets[conversationId] =
                all.length > 30 ? 30 : all.length;
          }
          return visible;
        }

        yield latest();
        await for (final _ in DemoStore.changes) {
          yield latest();
        }
      }

      return demoWatch();
    }

    return _store
        .collection('messages')
        .where('conversationId', isEqualTo: conversationId)
        .orderBy('createdAt', descending: true)
        .limit(30)
        .snapshots()
        .map((snapshot) {
          if (snapshot.docs.isNotEmpty &&
              !_messageCursors.containsKey(conversationId)) {
            // Point de départ de la pagination : le plus ancien des 30
            // messages affichés en direct.
            _messageCursors[conversationId] = snapshot.docs.last;
          }
          return _sortedAscending(
            snapshot.docs.map(
              (doc) => ChatMessage.fromMap(doc.data(), id: doc.id),
            ),
          );
        });
  }

  /// Dernier message de chaque conversation, en temps réel, pour la liste.
  ///
  /// Firestore limite `whereIn` à 30 valeurs : les conversations sont donc
  /// découpées en lots puis fusionnées.
  Stream<Map<String, ChatMessage>> watchLastMessages(
    List<String> conversationIds,
  ) {
    final allowed = conversationIds.toSet();
    if (allowed.isEmpty) {
      return Stream<Map<String, ChatMessage>>.value(
        <String, ChatMessage>{},
      );
    }

    Map<String, ChatMessage> lastOf(Iterable<ChatMessage> messages) {
      final result = <String, ChatMessage>{};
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

    if (demo) {
      Stream<Map<String, ChatMessage>> demoWatch() async* {
        yield lastOf(DemoStore.messages);
        await for (final _ in DemoStore.changes) {
          yield lastOf(DemoStore.messages);
        }
      }

      return demoWatch();
    }

    Stream<Map<String, ChatMessage>> watchChunk(List<String> ids) {
      return _store
          .collection('messages')
          .where('conversationId', whereIn: ids)
          .snapshots()
          .map(
            (snapshot) => lastOf(
              snapshot.docs.map(
                (doc) => ChatMessage.fromMap(doc.data(), id: doc.id),
              ),
            ),
          );
    }

    final chunks = chunkIds(allowed.toList());
    if (chunks.length == 1) {
      return watchChunk(chunks.first);
    }

    late StreamController<Map<String, ChatMessage>> controller;
    final latestByChunk = List<Map<String, ChatMessage>>.filled(
      chunks.length,
      <String, ChatMessage>{},
    );
    final subscriptions = <StreamSubscription<Map<String, ChatMessage>>>[];

    controller = StreamController<Map<String, ChatMessage>>(
      onListen: () {
        for (var i = 0; i < chunks.length; i++) {
          final index = i;
          subscriptions.add(
            watchChunk(chunks[index]).listen(
              (map) {
                latestByChunk[index] = map;
                final merged = <String, ChatMessage>{};
                for (final chunk in latestByChunk) {
                  merged.addAll(chunk);
                }
                if (!controller.isClosed) controller.add(merged);
              },
              onError: (Object error, StackTrace stackTrace) {
                if (!controller.isClosed) {
                  controller.addError(error, stackTrace);
                }
              },
            ),
          );
        }
      },
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        subscriptions.clear();
      },
    );
    return controller.stream;
  }

  /// Utilisateurs réels enregistrés dans `users/{uid}` (ou [SampleData] en
  /// mode démo uniquement).
  Stream<List<AppUser>> watchUsers() {
    if (demo) {
      return Stream<List<AppUser>>.value(SampleData.users);
    }
    return _store
        .collection(AppUser.collectionName)
        .snapshots()
        .map((snapshot) {
          final users = snapshot.docs.map(AppUser.fromFirestore).toList()
            ..sort(
              (a, b) =>
                  a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );
          return users;
        });
  }

  /// Envoie un message et retourne le message réellement enregistré (avec son
  /// identifiant Firestore). Les erreurs Firestore remontent à l'appelant.
  Future<ChatMessage> sendMessage(ChatMessage message) async {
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
      final saved = toSend.copyWith(id: id);
      DemoStore.messages.add(saved);
      DemoStore.notify();
      return saved;
    }

    final collection = _store.collection('messages');
    final reference = collection.doc();
    final saved = toSend.copyWith(id: reference.id);
    await reference.set(saved.toFirestore());
    return saved;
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
