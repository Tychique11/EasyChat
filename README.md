# EasyChat

Application de messagerie et de réseau social **FR ↔ EN**, en texte et en vocal.
Cible : Android et iOS (Flutter 3.44 / Dart 3.12).

## Démarrage

```bash
cd D:\EasyChat
flutter pub get
flutter analyze
flutter test
flutter run        # sur un appareil ou émulateur
```

> Les builds APK / IPA ne sont pas encore générés : on reste en développement.

## Architecture

```
lib/
  app.dart                 Racine MaterialApp (thème clair/sombre, routes)
  main.dart                Point d'entrée + initialisation Firebase
  core/
    bootstrap.dart         Init Firebase tolérante si config absente
    enums/app_enums.dart   AppLanguage, InteractionMode (contrat commun)
    routes.dart            Noms de routes partagés
  models/                  AppUser, ChatMessage, SocialPost
  theme/app_theme.dart     Thème visuel unique (clair + sombre)
  features/
    shell/dev_home.dart    Accueil temporaire pendant l'intégration
    auth|profile|settings/ Membre 2
    feed/                  Membre 3
    chat/                  Membre 4
    call/                  Membres 4 (UI) et 6 (logique)
  services/
    voice/                 Membre 5 (STT / TTS / permissions)
    translation/           Membre 6 (traduction gratuite)
```

## Équipe

Clone le dépôt, puis **un seul membre par branche** (déjà créées sur GitHub) :

```bash
git clone https://github.com/Tychique11/EasyChat.git
cd EasyChat
flutter pub get
git checkout feature/membre-2-auth-profil   # ou 3-feed, 4-chat, 5-voice, 6-translation-call
```

Ne jamais committer directement sur `main` ou `dev` : PR vers `dev` + 1 review.

## Documentation

- [Contrats techniques et signatures](docs/CONTRATS.md)
- [Règles Git, branches et PR](CONTRIBUTING.md)
- [Commandes de création des branches](docs/BRANCHES.md)
- [Fiche de mission à envoyer aux membres (+ prompts IA)](INSTRUCTIONS_EQUIPE.md)
- [Configuration Firebase](docs/FIREBASE.md)

## État

- [x] Projet Flutter Android + iOS
- [x] Thème clair / sombre et modèles Dart
- [x] Dépendances Firebase, vocal et traduction
- [x] Dépôt GitHub public + protections de branches (PR + 1 review)
- [x] Firebase Auth + Firestore (plan Spark gratuit, Storage non utilisé)
- [ ] Modules des membres 2 à 6

---

Membre 1 : Git, Firebase, thème global et intégration finale.
