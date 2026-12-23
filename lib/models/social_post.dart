import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/enums/app_enums.dart';
import '../core/l10n/language_detector.dart';
import 'model_helpers.dart';

enum PostType { text, voice }

extension PostTypeX on PostType {
  String get code => switch (this) {
    PostType.text => 'text',
    PostType.voice => 'voice',
  };

  static PostType fromCode(String? code) => switch (code?.toLowerCase()) {
    'voice' || 'audio' => PostType.voice,
    _ => PostType.text,
  };
}

/// Publication du fil d'actualité (contrat du Membre 1).
///
/// Collection Firestore : `posts/{id}`.
class SocialPost {
  static const collectionName = 'posts';

  final String id;
  final String authorId;
  final String authorName;
  final String? authorPhotoUrl;
  final String originalText;
  final String? translatedText;
  final AppLanguage originalLang;
  final AppLanguage targetLang;
  final PostType type;
  final String? audioUrl;
  final List<String> likedBy;
  final DateTime? createdAt;

  const SocialPost({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.originalText,
    this.authorPhotoUrl,
    this.translatedText,
    this.originalLang = AppLanguage.fr,
    this.targetLang = AppLanguage.en,
    this.type = PostType.text,
    this.audioUrl,
    this.likedBy = const <String>[],
    this.createdAt,
  });

  int get likeCount => likedBy.length;

  String textFor(AppLanguage viewerLang) => viewerLang == originalLang
      ? originalText
      : (translatedText ?? originalText);

  /// Langue réelle du texte original (détectée si possible, sinon stockée).
  AppLanguage get detectedLang =>
      LanguageDetector.detect(originalText) ?? originalLang;

  /// Texte et langue à lire par la synthèse vocale pour [viewerLanguage].
  ///
  /// - Texte traduit disponible et langue de l'utilisateur différente de la
  ///   langue réelle de l'original : on lit la traduction avec la voix de la
  ///   langue réelle de cette traduction (celle du téléphone quand elle
  ///   correspond).
  /// - Sinon on lit l'original avec la voix de sa langue réelle : un texte
  ///   français n'est jamais lu avec une voix anglaise.
  ({String text, AppLanguage language}) speechFor(AppLanguage viewerLanguage) {
    final source = detectedLang;
    if (viewerLanguage != source) {
      final translated = translatedText?.trim();
      if (translated != null && translated.isNotEmpty) {
        final actual = targetLang == viewerLanguage
            ? viewerLanguage
            : (LanguageDetector.detect(translated) ?? targetLang);
        return (text: translatedText!, language: actual);
      }
    }
    return (text: originalText, language: source);
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'authorId': authorId,
    'authorName': authorName,
    'authorPhotoUrl': authorPhotoUrl,
    'originalText': originalText,
    'translatedText': translatedText,
    'originalLang': originalLang.code,
    'targetLang': targetLang.code,
    'type': type.code,
    'audioUrl': audioUrl,
    'likedBy': likedBy,
    'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),
  };

  factory SocialPost.fromMap(Map<String, dynamic> map, {required String id}) {
    final rawLikes = map['likedBy'];
    return SocialPost(
      id: readString(map['id']) ?? id,
      authorId: readString(map['authorId']) ?? '',
      authorName: readString(map['authorName']) ?? '',
      authorPhotoUrl: readString(map['authorPhotoUrl']),
      originalText: readString(map['originalText']) ?? '',
      translatedText: readString(map['translatedText']),
      originalLang: AppLanguageX.fromCode(readString(map['originalLang'])),
      targetLang: AppLanguageX.fromCode(readString(map['targetLang'])),
      type: PostTypeX.fromCode(readString(map['type'])),
      audioUrl: readString(map['audioUrl']),
      likedBy: rawLikes is List
          ? rawLikes.map((e) => e.toString()).toList(growable: false)
          : const <String>[],
      createdAt: readDate(map['createdAt']),
    );
  }

  factory SocialPost.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return SocialPost.fromMap(doc.data() ?? <String, dynamic>{}, id: doc.id);
  }

  SocialPost copyWith({
    String? id,
    String? authorId,
    String? authorName,
    String? authorPhotoUrl,
    String? originalText,
    String? translatedText,
    AppLanguage? originalLang,
    AppLanguage? targetLang,
    PostType? type,
    String? audioUrl,
    List<String>? likedBy,
    DateTime? createdAt,
  }) {
    return SocialPost(
      id: id ?? this.id,
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
      authorPhotoUrl: authorPhotoUrl ?? this.authorPhotoUrl,
      originalText: originalText ?? this.originalText,
      translatedText: translatedText ?? this.translatedText,
      originalLang: originalLang ?? this.originalLang,
      targetLang: targetLang ?? this.targetLang,
      type: type ?? this.type,
      audioUrl: audioUrl ?? this.audioUrl,
      likedBy: likedBy ?? this.likedBy,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
