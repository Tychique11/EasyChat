import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/models/chat_message.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Récupère les messages d'une conversation en temps réel.
  /// Utilise les données de démonstration si Firestore est vide ou inaccessible.
  Stream<List<ChatMessage>> watchMessages(String conversationId) async* {
    try {
      final query = _firestore
          .collection(ChatMessage.collectionName)
          .where('conversationId', isEqualTo: conversationId)
          .orderBy('createdAt');

      await for (final snapshot in query.snapshots()) {
        if (snapshot.docs.isEmpty) {
          yield SampleData.messages
              .where((message) => message.conversationId == conversationId)
              .toList();
        } else {
          yield snapshot.docs
              .map((doc) => ChatMessage.fromFirestore(doc))
              .toList();
        }
      }
    } catch (_) {
      yield SampleData.messages
          .where((message) => message.conversationId == conversationId)
          .toList();
    }
  }

  /// Enregistre un nouveau message dans Firestore.
  Future<void> sendMessage(ChatMessage message) async {
    final reference = _firestore.collection(ChatMessage.collectionName).doc();

    final newMessage = message.copyWith(
      id: reference.id,
      createdAt: DateTime.now(),
    );

    await reference.set(newMessage.toMap());
  }
}
