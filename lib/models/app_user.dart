import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/enums/app_enums.dart';
import 'model_helpers.dart';

/// Utilisateur EasyChat.
class AppUser {
  static const collectionName = 'users';

  final String id;
  final String name;
  final String email;
  final AppLanguage preferredLang;
  final InteractionMode preferredMode;
  final String? photoUrl;
  final String? gender; // 'male', 'female', 'other'
  final DateTime? birthDate;
  final DateTime? createdAt;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.preferredLang = AppLanguage.fr,
    this.preferredMode = InteractionMode.text,
    this.photoUrl,
    this.gender,
    this.birthDate,
    this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'email': email,
    'preferredLang': preferredLang.code,
    'preferredMode': preferredMode.code,
    'photoUrl': photoUrl,
    'gender': gender,
    'birthDate': birthDate == null ? null : Timestamp.fromDate(birthDate!),
    'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),
  };

  factory AppUser.fromMap(Map<String, dynamic> map, {required String id}) {
    return AppUser(
      id: readString(map['id']) ?? id,
      name: readString(map['name']) ?? '',
      email: readString(map['email']) ?? '',
      preferredLang: AppLanguageX.fromCode(readString(map['preferredLang'])),
      preferredMode: InteractionModeX.fromCode(
        readString(map['preferredMode']),
      ),
      photoUrl: readString(map['photoUrl']),
      gender: readString(map['gender']),
      birthDate: readDate(map['birthDate']),
      createdAt: readDate(map['createdAt']),
    );
  }

  factory AppUser.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return AppUser.fromMap(doc.data() ?? <String, dynamic>{}, id: doc.id);
  }

  AppUser copyWith({
    String? id,
    String? name,
    String? email,
    AppLanguage? preferredLang,
    InteractionMode? preferredMode,
    String? photoUrl,
    String? gender,
    DateTime? birthDate,
    DateTime? createdAt,
  }) {
    return AppUser(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      preferredLang: preferredLang ?? this.preferredLang,
      preferredMode: preferredMode ?? this.preferredMode,
      photoUrl: photoUrl ?? this.photoUrl,
      gender: gender ?? this.gender,
      birthDate: birthDate ?? this.birthDate,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
