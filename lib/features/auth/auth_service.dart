import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/models/app_user.dart';

/// Erreur d'authentification portant un message lisible en français.
///
/// Les écrans n'affichent jamais le code brut de Firebase : ils attrapent
/// `AuthException` et montrent `message`.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => 'AuthException: $message';
}

/// Authentification e-mail / mot de passe + profil `users/{uid}` (Membre 2).
///
/// - [auth] et [firestore] sont injectables pour les tests ; par défaut les
///   instances Firebase sont résolues **paresseusement** au premier appel, ce
///   qui permet de construire le service sans Firebase initialisé.
/// - En cas d'indisponibilité de Firestore après une connexion réussie, un
///   profil minimal est dérivé du compte Firebase (fallback anti-blocage).
class AuthService {
  AuthService({this.auth, this.firestore, this.demo = false});

  /// Injectables pour les tests ; `null` = instances Firebase par défaut.
  final FirebaseAuth? auth;
  final FirebaseFirestore? firestore;

  /// Mode démonstration : connexion locale sans Firebase (web/desktop).
  final bool demo;

  AppUser? _demoCurrentUser;

  FirebaseAuth get _firebaseAuth => auth ?? FirebaseAuth.instance;
  FirebaseFirestore get _firebaseFirestore =>
      firestore ?? FirebaseFirestore.instance;

  /// Flux de l'état de connexion Firebase (`null` = déconnecté).
  Stream<User?> get authStateChanges =>
      demo ? Stream<User?>.value(null) : _firebaseAuth.authStateChanges();

  /// Utilisateur Firebase courant, ou `null` si Firebase n'est pas prêt.
  User? get currentUser {
    if (demo) {
      return null;
    }
    try {
      return _firebaseAuth.currentUser;
    } catch (_) {
      return null;
    }
  }

  /// Crée le compte Firebase puis le document `users/{uid}`.
  ///
  /// Retourne l'[AppUser] créé, ou `null` si Firebase ne renvoie pas d'UID.
  /// Lève [AuthException] avec un message français en cas d'échec.
  Future<AppUser?> register({
    required String email,
    required String password,
    required String name,
    AppLanguage language = AppLanguage.fr,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = name.trim();
    if (demo) {
      return AppUser(
        id: 'demo-${DateTime.now().microsecondsSinceEpoch}',
        name: cleanName,
        email: cleanEmail,
        preferredLang: language,
        preferredMode: InteractionMode.text,
        createdAt: DateTime.now(),
      );
    }
    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        return null;
      }
      final profile = AppUser(
        id: firebaseUser.uid,
        name: cleanName,
        email: cleanEmail,
        preferredLang: language,
        preferredMode: InteractionMode.text,
        createdAt: DateTime.now(),
      );
      // Anti-blocage : si Firestore est momentanément indisponible, le compte
      // Auth existe déjà et le document sera recréé à la prochaine connexion.
      await _tryWriteProfile(profile);
      return profile;
    } on FirebaseAuthException catch (error) {
      throw AuthException(messageForAuthCode(error.code, language));
    } on FirebaseException {
      throw AuthException(AppStrings(language).authNetwork);
    }
  }

  /// Connecte l'utilisateur puis lit `users/{uid}`.
  ///
  /// Si le document n'existe pas (compte créé hors application), il est créé.
  /// Lève [AuthException] avec un message français en cas d'échec.
  Future<AppUser?> signIn({
    required String email,
    required String password,
    AppLanguage language = AppLanguage.fr,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (demo) {
      for (final user in SampleData.users) {
        if (user.email.toLowerCase() == cleanEmail) {
          _demoCurrentUser = user;
          return user;
        }
      }
      final localPart = cleanEmail.contains('@')
          ? cleanEmail.split('@').first
          : cleanEmail;
      final fallback = AppUser(
        id: 'demo-user',
        name: localPart.isEmpty ? 'Utilisateur' : localPart,
        email: cleanEmail,
        preferredLang: language,
        preferredMode: InteractionMode.text,
        createdAt: DateTime.now(),
      );
      _demoCurrentUser = fallback;
      return fallback;
    }
    try {
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        return null;
      }
      final existing = await _tryReadProfile(firebaseUser.uid);
      if (existing != null) {
        return existing;
      }
      final profile = AppUser(
        id: firebaseUser.uid,
        name: _fallbackName(firebaseUser),
        email: (firebaseUser.email ?? cleanEmail).toLowerCase(),
        preferredLang: language,
        createdAt: DateTime.now(),
      );
      await _tryWriteProfile(profile);
      return profile;
    } on FirebaseAuthException catch (error) {
      throw AuthException(messageForAuthCode(error.code, language));
    } on FirebaseException {
      throw AuthException(AppStrings(language).authNetwork);
    }
  }

  /// Met à jour des champs de profil optionnels (best-effort).
  Future<void> updateProfileFields({
    required String uid,
    String? gender,
    DateTime? birthDate,
    String? photoUrl,
  }) async {
    if (demo || uid.isEmpty) return;
    final data = <String, dynamic>{};
    if (gender != null) data['gender'] = gender;
    if (birthDate != null) data['birthDate'] = Timestamp.fromDate(birthDate);
    if (photoUrl != null) data['photoUrl'] = photoUrl;
    if (data.isEmpty) return;
    try {
      await _firebaseFirestore
          .collection(AppUser.collectionName)
          .doc(uid)
          .set(data, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Déconnecte l'utilisateur. N'échoue jamais côté UI.
  Future<void> signOut() async {
    if (demo) {
      _demoCurrentUser = null;
      return;
    }
    try {
      await _firebaseAuth.signOut();
    } catch (_) {
      // Déjà déconnecté ou Firebase indisponible : rien à signaler.
    }
  }

  /// Profil de l'utilisateur réellement connecté, ou `null` si personne
  /// n'est connecté.
  Future<AppUser?> currentProfile() async {
    if (demo) {
      return _demoCurrentUser;
    }
    final firebaseUser = currentUser;
    if (firebaseUser == null) {
      return null;
    }
    final existing = await _tryReadProfile(firebaseUser.uid);
    if (existing != null) {
      return existing;
    }
    final profile = AppUser(
      id: firebaseUser.uid,
      name: _fallbackName(firebaseUser),
      email: (firebaseUser.email ?? '').toLowerCase(),
      createdAt: DateTime.now(),
    );
    await _tryWriteProfile(profile);
    return profile;
  }

  /// Messages localisés associés aux codes `FirebaseAuthException`.
  static String messageForAuthCode(
    String code, [
    AppLanguage language = AppLanguage.fr,
  ]) {
    final s = AppStrings(language);
    return switch (code) {
      'weak-password' => s.authWeakPassword,
      'email-already-in-use' => s.authEmailInUse,
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => s.authInvalidCredential,
      'invalid-email' => s.authInvalidEmail,
      'missing-password' => s.authMissingPassword,
      'missing-email' => s.authMissingEmail,
      'user-disabled' => s.authDisabled,
      'too-many-requests' => s.authTooMany,
      'network-request-failed' => s.authNetwork,
      _ => s.loginFailed,
    };
  }

  Future<AppUser?> _tryReadProfile(String uid) async {
    try {
      final doc = await _firebaseFirestore
          .collection(AppUser.collectionName)
          .doc(uid)
          .get();
      if (!doc.exists) {
        return null;
      }
      return AppUser.fromFirestore(doc);
    } catch (_) {
      return null;
    }
  }

  Future<void> _tryWriteProfile(AppUser profile) async {
    try {
      await _firebaseFirestore
          .collection(AppUser.collectionName)
          .doc(profile.id)
          .set(profile.toMap());
    } catch (_) {
      // Mode hors ligne / mock : le profil local reste utilisable.
    }
  }

  static String _fallbackName(User user) {
    final displayName = user.displayName?.trim() ?? '';
    if (displayName.isNotEmpty) {
      return displayName;
    }
    final email = user.email ?? '';
    final localPart = email.contains('@') ? email.split('@').first : email;
    return localPart.isEmpty ? 'Utilisateur' : localPart;
  }
}
