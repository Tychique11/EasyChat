import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale, WidgetsBinding;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/models/app_user.dart';

/// Langue de l'interface, langue native et mode de discussion.
///
/// La langue choisie pilote **toute l'application** : libellés de l'interface,
/// traduction des messages (STT/TTS) et voix des appels. Elle est détectée
/// depuis la locale du système au démarrage, peut être confirmée ou changée
/// à l'écran de choix de langue, et modifiée à tout moment dans les Paramètres
/// avec effet immédiat (sans redémarrage).
///
/// L'état est appliqué **immédiatement** en local puis écrit dans
/// `users/{uid}`. Si Firestore est indisponible, ou si l'utilisateur est un
/// profil mock (`SampleData`), l'application continue sans erreur.
class LanguageController extends ChangeNotifier {
  LanguageController({this.firestore});

  /// Injectable pour les tests ; `null` = `FirebaseFirestore.instance`.
  final FirebaseFirestore? firestore;

  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  /// Dernier code manuel persisté localement (choix explicite de l'utilisateur).
  static const String manualLanguageKey = 'easychat.manual_language_code';

  AppLanguage _language = AppLanguage.fr;
  InteractionMode _mode = InteractionMode.text;
  AppUser? _user;
  bool _loaded = false;
  bool _autoDetected = false;

  /// Langue active de l'interface, de la traduction et des appels.
  AppLanguage get language => _language;

  /// `true` si la langue provient de la détection automatique du système
  /// et n'a pas encore été confirmée par l'utilisateur.
  bool get isAutoDetected => _autoDetected;

  /// Locale Material correspondante (utilisée pour les sélecteurs de date…).
  Locale get locale => _language.locale;

  /// Langue détectée depuis la locale du système, sans effet de bord.
  ///
  /// Les 10 langues EasyChat sont reconnues ; toute autre langue du téléphone
  /// retombe sur l'anglais.
  static AppLanguage detectSystemLanguage() {
    try {
      return AppLanguageX.fromLocale(
        WidgetsBinding.instance.platformDispatcher.locale,
      );
    } catch (_) {
      return AppLanguage.en;
    }
  }

  /// Applique la langue du téléphone au démarrage, sauf si l'utilisateur a
  /// déjà fait un choix manuel (conservé localement et prioritaire).
  Future<void> applySystemLanguage() async {
    final manual = await _readManualLanguage();
    final detected = manual ?? detectSystemLanguage();
    final autoDetected = manual == null;
    if (_language == detected && _autoDetected == autoDetected) {
      return;
    }
    _language = detected;
    _autoDetected = autoDetected;
    notifyListeners();
  }

  Future<AppLanguage?> _readManualLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return AppLanguageX.tryFromCode(prefs.getString(manualLanguageKey));
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveManualLanguage(AppLanguage value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(manualLanguageKey, value.code);
    } catch (_) {
      // Stockage local indisponible : le choix reste appliqué en mémoire.
    }
  }

  /// Mode préféré : texte ou vocal.
  InteractionMode get mode => _mode;

  /// Profil courant (peut être `null` tant que [load] n'a pas été appelé).
  AppUser? get user => _user;

  /// `true` dès qu'un profil a été chargé (réel ou mock).
  bool get isLoaded => _loaded;

  /// Charge le profil puis se resynchronise depuis Firestore si possible.
  ///
  /// Un choix manuel enregistré localement reste prioritaire sur la langue du
  /// profil (et sur la langue du téléphone). Sinon la langue du profil est
  /// appliquée, et cette valeur est reportée dans Firestore si un choix
  /// manuel local plus récent existe.
  Future<void> load(AppUser user) async {
    final manual = await _readManualLanguage();
    _user = manual == null ? user : user.copyWith(preferredLang: manual);
    _language = _user!.preferredLang;
    _mode = user.preferredMode;
    _autoDetected = false;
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
        if (manual != null && manual != user.preferredLang) {
          _user = user.copyWith(preferredLang: manual);
          await _persist();
        }
        return;
      }
      final fresh = AppUser.fromFirestore(snapshot);
      final preferred = manual ?? fresh.preferredLang;
      final changed = preferred != _language || fresh.preferredMode != _mode;
      _user = fresh.copyWith(
        preferredLang: preferred,
        preferredMode: fresh.preferredMode,
      );
      _language = preferred;
      _mode = fresh.preferredMode;
      if (changed) {
        notifyListeners();
      }
      if (manual != null && fresh.preferredLang != manual) {
        await _persist();
      }
    } catch (_) {
      // Hors ligne / Firebase non initialisé : l'état local reste valable.
    }
  }

  /// Change la langue native/interface et persiste `preferredLang`.
  ///
  /// Un choix explicite est enregistré localement : au prochain lancement il
  /// reste prioritaire sur la langue du téléphone.
  Future<void> setLanguage(AppLanguage value) async {
    if (_language == value && !_autoDetected) {
      return;
    }
    _language = value;
    _autoDetected = false;
    notifyListeners();
    await _saveManualLanguage(value);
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
      await _db.collection(AppUser.collectionName).doc(updated.id).set(
        <String, dynamic>{
          'preferredLang': _language.code,
          'preferredMode': _mode.code,
        },
        SetOptions(merge: true),
      );
    } catch (_) {
      // L'état reste appliqué localement même si l'écriture échoue.
    }
  }

  /// Les profils de `SampleData` n'ont pas de document Firestore.
  static bool _isMockUser(AppUser user) =>
      SampleData.users.any((mock) => mock.id == user.id);
}
