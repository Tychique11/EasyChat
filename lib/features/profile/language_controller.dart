import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/models/app_user.dart';

/// Langue native de l'utilisateur et mode de discussion (contrat du bloc 0.11).
///
/// La langue choisie est la langue native de l'utilisateur (celle qu'il parle
/// et lit) : elle sert à la traduction (STT/TTS) et n'agit pas sur la langue
/// de l'interface, qui reste en français.
///
/// L'état est appliqué **immédiatement** en local puis écrit dans
/// `users/{uid}`. Si Firestore est indisponible, ou si l'utilisateur est un
/// profil mock (`SampleData`), l'application continue sans erreur.
class LanguageController extends ChangeNotifier {
  LanguageController({this.firestore});

  /// Injectable pour les tests ; `null` = `FirebaseFirestore.instance`.
  final FirebaseFirestore? firestore;

  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  AppLanguage _language = AppLanguage.fr;
  InteractionMode _mode = InteractionMode.text;
  AppUser? _user;
  bool _loaded = false;

  /// Langue native de l'utilisateur, utilisée pour la traduction.
  AppLanguage get language => _language;

  /// Mode préféré : texte ou vocal.
  InteractionMode get mode => _mode;

  /// Profil courant (peut être `null` tant que [load] n'a pas été appelé).
  AppUser? get user => _user;

  /// `true` dès qu'un profil a été chargé (réel ou mock).
  bool get isLoaded => _loaded;

  /// Charge le profil puis se resynchronise depuis Firestore si possible.
  Future<void> load(AppUser user) async {
    _user = user;
    _language = user.preferredLang;
    _mode = user.preferredMode;
    _loaded = true;
    notifyListeners();

    if (_isMockUser(user)) {
      return;
    }
    try {
      final snapshot = await _db
          .collection(AppUser.collectionName)
          .doc(user.id)
          .get();
      if (!snapshot.exists) {
        return;
      }
      final fresh = AppUser.fromFirestore(snapshot);
      final changed =
          fresh.preferredLang != _language || fresh.preferredMode != _mode;
      _user = fresh;
      _language = fresh.preferredLang;
      _mode = fresh.preferredMode;
      if (changed) {
        notifyListeners();
      }
    } catch (_) {
      // Hors ligne / Firebase non initialisé : l'état local reste valable.
    }
  }

  /// Change la langue native et persiste `preferredLang`.
  Future<void> setLanguage(AppLanguage value) async {
    if (_language == value) {
      return;
    }
    _language = value;
    notifyListeners();
    await _persist();
  }

  /// Change le mode et persiste `preferredMode`.
  Future<void> setMode(InteractionMode value) async {
    if (_mode == value) {
      return;
    }
    _mode = value;
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    final current = _user;
    if (current == null) {
      return;
    }
    final updated = current.copyWith(
      preferredLang: _language,
      preferredMode: _mode,
    );
    _user = updated;
    if (_isMockUser(updated)) {
      return;
    }
    try {
      await _db.collection(AppUser.collectionName).doc(updated.id).update({
        'preferredLang': _language.code,
        'preferredMode': _mode.code,
      });
    } catch (_) {
      // L'état reste appliqué localement même si l'écriture échoue.
    }
  }

  /// Les profils de `SampleData` n'ont pas de document Firestore.
  static bool _isMockUser(AppUser user) =>
      SampleData.users.any((mock) => mock.id == user.id);
}
