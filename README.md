# EasyChat

Application de messagerie et de réseau social multilingue, en texte et en vocal.
**10 langues** : `FR EN ES DE IT PT AR ZH JA KO`. Cible : Android et iOS
(Flutter 3.44 / Dart 3.12).

## Démarrage (selon la machine du testeur)

```bash
git clone https://github.com/Tychique11/EasyChat.git
cd EasyChat
flutter pub get
flutter analyze
flutter test
```

Le projet est configuré pour **Android, iOS et Web**. Lance-le selon ce que tu as sous la main :

| Plateforme | Commande | Prérequis |
|---|---|---|
| **Android** (émulateur ou téléphone) | `flutter devices` puis `flutter run -d <id>` | Android SDK **37** installé (`sdkmanager "platforms;android-37"`) — obligatoire à cause de `permission_handler_android` |
| **Navigateur** | `flutter run -d chrome` ou `flutter build web` | Chrome/Edge. Firebase et le micro ne sont pas disponibles : l’app démarre quand même avec les données fictives (`bootstrap.dart` tolère l’échec Firebase) |
| **Windows / macOS / Linux** | `flutter run -d windows` (ou `macos` / `linux`) | Le widget testing et l’UI fonctionnent ; le micro/STT natif reste indisponible |
| **iOS** | `flutter run` sur un Mac, ou ouvrir `ios/Runner.xcworkspace` dans Xcode | **macOS + Xcode uniquement** (impossible depuis Windows/Linux) |

> Sur navigateur et desktop, le bouton vocal n’est pas fonctionnel : la voix complète (STT → traduction → TTS) se teste sur Android/iOS. Les écrans, le fil, la messagerie et les appels restent testables partout grâce au **mode démo local** (`DemoStore`) : connexion, publications, messages et traduction fonctionnent sans Firebase.

> Si `flutter run -d chrome` reste sur `Waiting for connection...` puis affiche une page blanche (compilation debug DDC très lente sur certaines machines), utilise `flutter run -d chrome --release`. Alternative sans hot-reload : `flutter build web` puis `python -m http.server 8081 --directory build\web` et ouvrir `http://localhost:8081`.

> Un APK de debug est déjà généré : `build/app/outputs/flutter-apk/app-debug.apk`. Le build web est généré dans `build/web`.

## Parcours intégré

`Splash → Onboarding → Connexion/Inscription → Coque 3 onglets → Fil / Messages / Notifications → Chat → Appel traduit → Profil → Réglages`

La coque (`lib/features/shell/app_shell.dart`) affiche toujours **Accueil**, **Messages** et **Notifications** en bas d’écran :

- **Accueil** : uniquement le fil de publications, traduit dans la langue de lecture de chaque utilisateur ;
- **Messages** : recherche par nom, liste des correspondants et demandes d’ami ;
- **Notifications** : demandes reçues avec les boutons **Accepter / Refuser**.

Le fil ne contient aucune conversation : les discussions privées sont uniquement dans l’onglet Messages. Le titre d’une conversation porte le nom de l’autre personne chez chaque participant (comportement Messenger).

Toutes les routes de `AppRoutes` sont branchées dans `lib/app.dart`, dont `/notifications`. Les services sont créés dans `lib/main.dart` et injectés avec `provider` : `ThemeController`, `LanguageController`, `AuthService`, `VoiceService`, `TranslationService`, `FeedService`, `ChatService`, `CallService`.

La traduction utilise MyMemory (gratuit, sans clé) et retombe sur le texte original si le réseau est indisponible. En mode démo, les écritures restent en mémoire pendant la session.

## Comptes de test (équipe)

Comptes Firebase Auth (mot de passe commun : `123456`) pour tester la messagerie en temps réel :

| Nom | Email |
|---|---|
| Tychique AHISSOU | `tychiqueahissou@gmail.com` |
| Bradley Hounkpe | `princebradley.hounkpe@gmail.com` |
| Liamidi Ahouansou | `liamidiahouansoumachekourath@gmail.com` |
| Mirabelle DKP | `mirabelledkp2@gmail.com` |
| Mouchfiq Atchade | `mouchfiqatchade2@gmail.com` |

Chaque membre se connecte avec son email + `123456`, ouvre **Messages**, choisit un nom et discute. Les profils Firestore `users/{uid}` correspondants ont été créés.

## Style par plateforme

- **iOS** : navigation Cupertino translucide effet « liquid glass », icônes
  `CupertinoIcons` (maison / bulle / cloche) et transitions douces.
- **Android** : `NavigationBar` Material 3 à contours modernes
  (`home_outlined`, `chat_bubble_outline`, `notifications_none`).

Le rendu est choisi automatiquement via `defaultTargetPlatform`. Le code iOS est
écrit mais ne peut pas être compilé/testé depuis Windows : utiliser un Mac avec
Xcode pour valider l’APK/IPA et le rendu Cupertino.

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
    auth|profile|settings/ Membre 2
    feed/                  Membre 3 (publications uniquement)
    chat/                  Membre 4 (messagerie + traduction)
    notifications/         Écran notifications
    shell/                 Coque 3 onglets adaptative iOS/Android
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
- [x] Modules des membres 2 à 6 intégrés (auth, profil, feed, chat, appel, vocal, traduction)
- [x] Routes branchées + mode démo sans Firebase (web/desktop)
- [x] Coque 3 onglets, recherche par nom, demandes d’ami et règle 1 message
- [x] 10 langues pour traduction, sélecteurs, STT et TTS

---

Membre 1 : Git, Firebase, thème global et intégration finale.
