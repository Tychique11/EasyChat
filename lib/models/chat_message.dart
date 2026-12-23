import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/enums/app_enums.dart';
import '../core/l10n/language_detector.dart';
import 'model_helpers.dart';

enum MessageType { text, voice }

extension MessageTypeX on MessageType {
  String get code => switch (this) {
    MessageType.text => 'text',
    MessageType.voice => 'voice',
  };

  static MessageType fromCode(String? code) => switch (code?.toLowerCase()) {
    'voice' || 'audio' => MessageType.voice,
    _ => MessageType.text,
  };
}

/// Message d'une conversation traduite (contrat du Membre 1).
///
/// Collection Firestore : `messages/{id}`, avec un champ `conversationId`.
class ChatMessage {
  static const collectionName = 'messages';

  final String id;
  final String conversationId;
  final String senderId;
  final String? recipientId;
  final List<String> participantIds;
  final String senderName;
  final String originalText;
  final String? translatedText;
  final AppLanguage originalLang;
  final AppLanguage targetLang;
  final MessageType type;
  final String? audioUrl;
  final int? audioDurationMs;
  final int? audioSizeBytes;
  final int? audioChunkCount;
  final String? audioMimeType;
  final DateTime? createdAt;

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    this.recipientId,
    this.participantIds = const <String>[],
    required this.senderName,
    required this.originalText,
    this.translatedText,
    this.originalLang = AppLanguage.fr,
    this.targetLang = AppLanguage.en,
    this.type = MessageType.text,
    this.audioUrl,
    this.audioDurationMs,
    this.audioSizeBytes,
    this.audioChunkCount,
    this.audioMimeType,
    this.createdAt,
  });

  bool get isVoice => type == MessageType.voice || audioUrl != null;

  /// Langue réelle du texte original (détectée si possible, sinon stockée).
  ///
  /// Permet de ne pas proposer « Traduire » pour un message déjà rédigé dans
  /// la langue de l'utilisateur, même si `originalLang` est erroné.
  AppLanguage get detectedLang =>
      LanguageDetector.detect(originalText) ?? originalLang;

  /// Texte à afficher selon la langue de l'utilisateur courant.
  String textFor(AppLanguage viewerLang) => viewerLang == originalLang
      ? originalText
      : (translatedText ?? originalText);

  /// Texte affiché par défaut (traduit si disponible).
  String get displayText =>
      (translatedText != null && translatedText!.trim().isNotEmpty)
      ? translatedText!
      : originalText;

  Map<String, dynamic> toFirestore() => toMap();

  Map<String, dynamic> toMap() => {
    'id': id,
    'conversationId': conversationId,
    'senderId': senderId,
    'recipientId': recipientId,
    'participantIds': participantIds,
    'senderName': senderName,
    'originalText': originalText,
    'translatedText': translatedText,
    'originalLang': originalLang.code,
    'targetLang': targetLang.code,
    'type': type.code,
    'audioUrl': audioUrl,
    'audioDurationMs': audioDurationMs,
    'audioSizeBytes': audioSizeBytes,
    'audioChunkCount': audioChunkCount,
    'audioMimeType': audioMimeType,
    'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),
  };

  factory ChatMessage.fromMap(Map<String, dynamic> map, {required String id}) {
    return ChatMessage(
      id: readString(map['id']) ?? id,
      conversationId: readString(map['conversationId']) ?? '',
      senderId: readString(map['senderId']) ?? '',
      recipientId: readString(map['recipientId']),
      participantIds: map['participantIds'] is Iterable
          ? (map['participantIds'] as Iterable)
                .whereType<String>()
                .toSet()
                .toList(growable: false)
          : const <String>[],
      senderName: readString(map['senderName']) ?? '',
      originalText: readString(map['originalText']) ?? '',
      translatedText: readString(map['translatedText']),
      originalLang: AppLanguageX.fromCode(readString(map['originalLang'])),
      targetLang: AppLanguageX.fromCode(readString(map['targetLang'])),
      type: MessageTypeX.fromCode(readString(map['type'])),
      audioUrl: readString(map['audioUrl']),
      audioDurationMs: (map['audioDurationMs'] as num?)?.toInt(),
      audioSizeBytes: (map['audioSizeBytes'] as num?)?.toInt(),
      audioChunkCount: (map['audioChunkCount'] as num?)?.toInt(),
      audioMimeType: readString(map['audioMimeType']),
      createdAt: readDate(map['createdAt']),
    );
  }

  factory ChatMessage.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return ChatMessage.fromMap(doc.data() ?? <String, dynamic>{}, id: doc.id);
  }

  ChatMessage copyWith({
    String? id,
    String? conversationId,
    String? senderId,
    String? recipientId,
    List<String>? participantIds,
    String? senderName,
    String? originalText,
    String? translatedText,
    AppLanguage? originalLang,
    AppLanguage? targetLang,
    MessageType? type,
    String? audioUrl,
    int? audioDurationMs,
    int? audioSizeBytes,
    int? audioChunkCount,
    String? audioMimeType,
    DateTime? createdAt,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      senderId: senderId ?? this.senderId,
      recipientId: recipientId ?? this.recipientId,
      participantIds: participantIds ?? this.participantIds,
      senderName: senderName ?? this.senderName,
      originalText: originalText ?? this.originalText,
      translatedText: translatedText ?? this.translatedText,
      originalLang: originalLang ?? this.originalLang,
      targetLang: targetLang ?? this.targetLang,
      type: type ?? this.type,
      audioUrl: audioUrl ?? this.audioUrl,
      audioDurationMs: audioDurationMs ?? this.audioDurationMs,
      audioSizeBytes: audioSizeBytes ?? this.audioSizeBytes,
      audioChunkCount: audioChunkCount ?? this.audioChunkCount,
      audioMimeType: audioMimeType ?? this.audioMimeType,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
