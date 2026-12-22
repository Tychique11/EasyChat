# EasyChat — Fiche de mission de l'équipe

> **Comment utiliser ce fichier** : chacun reçoit ce `.md`, le colle en entier dans
> son assistant IA (ChatGPT, Copilot, Claude…) et ajoute une seule phrase :
> **« Je suis le Membre N, donne-moi le code et les étapes étape par étape. »**
> L'assistant doit lire le **bloc 0 (commun)** puis **uniquement la section du
> membre concerné**. Les autres sections sont ignorées.

---

## BLOC 0 — CONTEXTE COMMUN (à donner à l'assistant, quel que soit le membre)

### 0.1 Le projet

- Application Flutter **EasyChat**, messagerie + réseau social en **10 langues**
  (`FR EN ES DE IT PT AR ZH JA KO`), en texte et en vocal. Cibles : **Android et
  iOS**. Aucun build APK/IPA à faire par les membres.
- Flutter **3.44** / Dart **3.12**. Le projet existe déjà dans `D:\EasyChat` et
  compile (`flutter analyze` → 0 erreur, `flutter test` → 1 test OK).
- Dépôt GitHub public : **https://github.com/Tychique11/EasyChat**
- Style visuel : application de messagerie moderne, propre, clair + sombre.

### 0.2 Git — règle absolue

- Une seule personne par branche, **déjà créée sur GitHub** :

| Membre | Branche |
|---|---|
| 1 | `feature/membre-1-base` |
| 2 | `feature/membre-2-auth-profil` |
| 3 | `feature/membre-3-feed` |
| 4 | `feature/membre-4-chat` |
| 5 | `feature/membre-5-voice` |
| 6 | `feature/membre-6-translation-call` |

- Premier lancement :

```bash
git clone https://github.com/Tychique11/EasyChat.git
cd EasyChat
flutter pub get
git checkout feature/membre-<N>-<suffixe>
git pull origin feature/membre-<N>-<suffixe>
```

- **Ne jamais** committer directement sur `main` ou `dev` (protection active).
- Fin de travail : `dart format lib test`, `flutter analyze`, `flutter test`,
  puis `git add`, `git commit`, `git push` sur **sa** branche, puis **PR vers
  `dev`** avec 1 validation d'un collègue.
- Pour récupérer le code d'un collègue sans attendre sa PR :
  `git fetch origin` puis `git checkout -b test-membre-3 origin/feature/membre-3-feed`.

### 0.3 Fichiers partagés — NE PAS MODIFIER

Appartenance au **Membre 1** (intégration) :

```
lib/app.dart
lib/main.dart
lib/core/**
lib/models/**
lib/theme/**
lib/features/friends/**
lib/features/notifications/**
lib/features/shell/**
pubspec.yaml
pubspec.lock
android/**
ios/**
firebase.json
firestore.rules
lib/firebase_options.dart
```

Chaque membre **crée ses fichiers uniquement dans son propre dossier** :
`lib/features/<module>/` ou `lib/services/<module>/` (voir sa section).
Si tu as besoin d'une modification ailleurs, **écris au Membre 1**, ne la fais pas.

### 0.4 Firebase — déjà configuré, ne pas refaire

- Projet : **`easychat-tychique-2026`** (plan Spark, gratuit, aucune CB).
- Console : https://console.firebase.google.com/project/easychat-tychique-2026/overview
- **Authentication** : fournisseur *Adresse e-mail/mot de passe* **déjà activé**.
- **Firestore** : base `(default)`, région `eur3`, règles déployées.
- **Firebase Storage n'est PAS utilisé** (Blaze payant obligatoire). Conséquences :
  - les champs `audioUrl`, `photoUrl`, `authorPhotoUrl` restent **`null`** ;
  - la voix est transmise comme **texte transcrit puis traduit**, relu avec
    `flutter_tts` (bouton ▶) ;
  - les avatars sont des **initiales** ;
  - ne pas appeler `FirebaseStorage`, ne pas ajouter `firebase_storage`.
- Firebase est initialisé dans `lib/core/bootstrap.dart` via
  `DefaultFirebaseOptions.currentPlatform` — ne pas y toucher.

### 0.5 Dépendances déjà présentes (ne pas les modifier)

`firebase_core`, `firebase_auth`, `cloud_firestore`, `provider`,
`permission_handler`, `speech_to_text`, `flutter_tts`, `just_audio`, `http`,
`intl`, `flutter_localizations`, `mocktail`, `cupertino_icons`, `flutter_lints`.

### 0.6 Enums communs — les réutiliser, ne pas les redéfinir

`lib/core/enums/app_enums.dart`

```dart
enum AppLanguage { fr, en, es, de, it, pt, ar, zh, ja, ko }
extension AppLanguageX on AppLanguage {
  String get code;        // 'fr'...'zh-CN' → Firestore / MyMemory
  String get localeCode;  // 'fr_FR'...'ko_KR' → STT / TTS
  String get shortCode;   // 'FR', 'ZH', 'KO' → pastilles UI
  String get displayName; // libellé dans les sélecteurs
  AppLanguage get other;  // FR ↔ EN, sinon anglais par défaut
  static AppLanguage fromCode(String? code);
}

enum InteractionMode { text, voice }
extension InteractionModeX on InteractionMode {
  String get code; // 'text' | 'voice'
  static InteractionMode fromCode(String? code);
}
```

Import : `import 'package:easy_chat/core/enums/app_enums.dart';`

### 0.7 Modèles communs — les utiliser tels quels

`lib/models/` — chacun possède `fromMap`, `fromFirestore`, `toMap`, `copyWith`.

| Classe | Collection | Champs |
|---|---|---|
| `AppUser` | `users/{uid}` | `id`, `name`, `email`, `preferredLang` (défaut `fr`), `preferredMode` (défaut `text`), `photoUrl?`, `createdAt?` |
| `ChatMessage` | `messages/{id}` | `id`, `conversationId`, `senderId`, `senderName`, `originalText`, `translatedText?`, `originalLang` (`fr`), `targetLang` (`en`), `type` (`MessageType.text/voice`), `audioUrl?`, `createdAt?` |
| `SocialPost` | `posts/{id}` | `id`, `authorId`, `authorName`, `authorPhotoUrl?`, `originalText`, `translatedText?`, `originalLang`, `targetLang`, `type` (`PostType.text/voice`), `audioUrl?`, `likedBy` (`List<String>`), `createdAt?` |

Methods utiles :

```dart
String textFor(AppLanguage viewerLang); // affiche l'original ou la traduction
bool get isVoice;                        // ChatMessage uniquement
int get likeCount;                       // SocialPost uniquement
```

Exemple d'écriture Firestore :

```dart
final ref = FirebaseFirestore.instance
    .collection(SocialPost.collectionName)
    .doc();                       // génère l'id
await ref.set(post.copyWith(id: ref.id).toMap());
```

Règles de sécurité : lecture réservée aux utilisateurs connectés ; un document
`users/{uid}`, `posts/{postId}` ou `messages/{messageId}` n'est modifiable que par
son auteur. Tant que l'auth du Membre 2 n'est pas fusionnée, **prévoir un fallback
mock** : ne pas faire planter l'écran si l'utilisateur n'est pas connecté.

### 0.8 Données mock — disponibles immédiatement

```dart
import 'package:easy_chat/core/mock/sample_data.dart';
```

- `SampleData.me` (`AppUser` « Moi », `fr`, `text`)
- `SampleData.users` (3 utilisateurs : `me`, Léa Martin `u1` `fr`, John Carter `u2` `en`)
- `SampleData.posts` (2 `SocialPost`, dont un `voice`)
- `SampleData.messages` (2 `ChatMessage` de la conversation `c1`, dont un `voice`)

**Règle anti-blocage** : les Membres 3 et 4 développent d'abord leurs écrans avec
ces listes, sans attendre la traduction (Membre 6), le moteur vocal (Membre 5) ou
l'auth (Membre 2).

### 0.9 Routes partagées

`package:easy_chat/core/routes.dart` → `AppRoutes` :

```
home '/' · login '/login' · register '/register' · profile '/profile'
settings '/settings' · feed '/feed' · postCreate '/post/create'
conversations '/conversations' · notifications '/notifications'
chat '/chat' · call '/call'
```

`/feed`, `/conversations` et `/notifications` pointent vers la coque à 3 onglets
`AppShell` (index 0, 1, 2). Le titre de `/chat` reçoit une `Map`
`{conversationId, peerId, peerName}` pour afficher le nom de l’autre personne.

**Ne pas modifier `app.dart`** : chaque membre expose un widget public avec un
constructeur sans paramètre obligatoire, puis envoie au Membre 1 un « message
d'intégration » : chemin d'import + nom de classe + éventuels callbacks.
Le Membre 1 injecte les routes dans `EasyChatApp(routes: {...})`.

### 0.10 Règles UI

- Utiliser `Theme.of(context)` / `colorScheme`, jamais de couleurs codées en dur.
- S'appuyer sur `AppTheme.light` et `AppTheme.dark` (déjà définis).
- Material 3, cartes arrondies, bulles de conversation, icônes cohérentes.
- Navigation basse obligatoire : **Accueil**, **Messages**, **Notifications**.
  Sous iOS, utiliser `CupertinoTabBar` translucide effet « liquid glass » ;
  sous Android, `NavigationBar` Material 3 à icônes contourées.
- Texte par défaut en français ; tous les sélecteurs utilisent
  `AppLanguage.values` (10 langues), jamais une liste FR/EN codée en dur.
- Écrans adaptatifs (mobile étroit + tablette).
- Pas de `firebase_storage`, pas de build APK/IPA, pas de modification de
  `pubspec.yaml`.

### 0.11 Contrats de services attendus (à respecter exactement)

```dart
// Membre 2 — lib/features/profile/language_controller.dart
class LanguageController extends ChangeNotifier {
  AppLanguage get language;
  InteractionMode get mode;
  Future<void> load(AppUser user);
  Future<void> setLanguage(AppLanguage value);
  Future<void> setMode(InteractionMode value);
}

// Membre 2 — lib/features/settings/theme_controller.dart
class ThemeController extends ChangeNotifier {
  ThemeMode get mode;
  void setMode(ThemeMode value);
}

// Membre 5 — lib/services/voice/voice_service.dart
class VoiceService {
  Future<bool> requestMicrophonePermission();
  Future<String?> listenAndTranscribe(AppLanguage language); // null = annulé
  Future<void> speak(String text, {required AppLanguage language});
  Future<void> stopSpeaking();
}

// Membre 6 — lib/services/translation/translation_service.dart
class TranslationService {
  Future<String> translate(String text, {
    required AppLanguage from,
    required AppLanguage to,
  }); // retourne le texte original en cas d'échec réseau
}

// Membre 6 — lib/features/call/models/call_state.dart
enum CallPhase { idle, initiating, active, ended }
class CallState {
  final CallPhase phase;
  final String callId;
  final String? localText;
  final String? remoteText;
  final AppLanguage myLanguage;
  final AppLanguage remoteLanguage;
  final DateTime? updatedAt;
}

// Membre 6 — lib/features/call/call_service.dart
class CallService {
  Stream<CallState> watchCall(String callId);
  Future<void> startTranslatedCall({
    required String callId,
    required AppLanguage myLanguage,
  });
  Future<void> endCall(String callId);
}
```

### 0.12 Nouvelle règle messagerie / amis (commun)

Le fil est **uniquement** un fil de publications. Les discussions privées sont
dans l’onglet Messages, avec recherche par nom pour commencer une conversation.

Avant l’ajout comme ami, **un seul message** est autorisé :

1. l’utilisateur cherche une personne, écrit son message d’introduction ;
2. une demande `friendships/{uidA|uidB}` est créée avec `introMessage` ;
3. toute tentative d’envoi suivante lève `ChatLockedException` tant que
   `status != friends` ;
4. l’autre utilisateur accepte dans **Notifications** ; le titre et les envois
   se débloquent des deux côtés.

Contrats à utiliser (déjà intégrés par le Membre 1) :

```dart
// lib/features/friends/friendship.dart
enum FriendshipStatus { none, pendingSent, pendingReceived, friends }
class Friendship {
  static String pairId(String a, String b); // ids triés, séparés par '|'
  FriendshipStatus statusFor(String viewerId);
  String peerIdOf(String viewerId);
  String? introMessage; // marqueur du message unique
}

// lib/features/friends/friend_service.dart
class FriendService {
  Stream<List<Friendship>> watchFriendships(String viewerId);
  Stream<List<Friendship>> watchIncoming(String viewerId);
  Future<Friendship?> requestBetween(String viewerId, String peerId);
  Future<FriendshipStatus> statusBetween(String viewerId, String peerId);
  Future<Friendship> sendRequest({
    required AppUser from,
    required AppUser to,
    String? introMessage,
  });
  Future<Friendship> recordIntroMessage({
    required String fromId,
    required String toId,
    required String message,
  });
  Future<void> acceptRequest(Friendship request);
  Future<void> declineRequest(Friendship request);
}

// lib/features/chat/chat_service.dart
Future<void> sendMessage(ChatMessage message, {bool intro = false});
```

`intro: true` ne doit être utilisé que par l’écran qui crée la demande. Les
messages sont traduits dans la langue de lecture du viewer, les publications
dans la langue de lecture/écoute du viewer : les deux sont indépendants.

### 0.13 Checklist avant PR (identique pour tous)

```bash
dart format lib test
flutter analyze      # doit afficher "No issues found!"
flutter test         # tous les tests verts
git status --short   # aucun fichier inattendu
git add -A && git commit -m "feat(membre-N): ..." && git push
```

Puis ouvrir la PR vers `dev` et envoyer dans le canal équipe le **message
d'intégration** (fichiers créés, imports, noms de classes, callbacks attendus).

---

## MEMBRE 2 — Auth / Profil / Langue

**Branche** : `feature/membre-2-auth-profil`
**Dossiers autorisés** : `lib/features/auth/`, `lib/features/profile/`,
`lib/features/settings/`, `test/auth_test.dart`.

### Objectif

Inscription / connexion e-mail + mot de passe, création du profil Firestore,
choix de la langue et du mode (texte/vocal), réglage clair/sombre, déconnexion.

### Étapes à donner à l'assistant IA

1. `lib/features/auth/auth_service.dart` — classe `AuthService` :
   - `Stream<User?> get authStateChanges => FirebaseAuth.instance.authStateChanges();`
   - `Future<AppUser?> register({required String email, required String password, required String name})`
     → `createUserWithEmailAndPassword`, puis écrire `users/{uid}` avec
     `AppUser.toMap()` (`createdAt: DateTime.now()`), retourner l'`AppUser`.
   - `Future<AppUser?> signIn({required String email, required String password})`
     → `signInWithEmailAndPassword`, puis lire `users/{uid}` via
     `AppUser.fromFirestore` (créer le doc s'il manque).
   - `Future<void> signOut()`.
   - Gérer `FirebaseAuthException` avec messages français (`weak-password`,
     `email-already-in-use`, `invalid-credential`, `invalid-email`).
2. `lib/features/auth/login_screen.dart` → `class LoginScreen extends StatelessWidget` :
   formulaire email/mot de passe, validation, indicateur de chargement,
   message d'erreur lisible, lien vers l'inscription (`Navigator.of(context).pushNamed(AppRoutes.register)`).
   À la réussite : `Navigator.of(context).pushReplacementNamed(AppRoutes.feed)`.
3. `lib/features/auth/register_screen.dart` → `class RegisterScreen extends StatelessWidget` :
   mêmes champs + nom affiché, puis connexion automatique vers `/feed`.
4. `lib/features/profile/profile_screen.dart` → `class ProfileScreen extends StatefulWidget` :
   affiche nom, e-mail, initiales en avatar, sélecteur des **10 langues** via `AppLanguage.values`
   sauvegarde via `LanguageController`, bouton déconnexion. Le mode Texte / Vocal se choisit dans la conversation, pas sur le profil.
5. `lib/features/profile/language_controller.dart` → `LanguageController` exactement
   comme dans le bloc 0.11, avec `Provider<LanguageController>` fourni plus haut
   par le Membre 1 (le contrôleur lit/écrit `users/{uid}`).
6. `lib/features/settings/settings_screen.dart` → `class SettingsScreen extends StatelessWidget` :
   choix `ThemeMode.system / light / dark` via `ThemeController`, langue, mode,
   déconnexion.
7. `lib/features/settings/theme_controller.dart` → `ThemeController` exactement
   comme dans le bloc 0.11 (`setMode` appelle `notifyListeners()`).
8. `test/auth_test.dart` : test de validation des champs (e-mail invalide,
   mot de passe trop court) avec `mocktail` si besoin.

### Message d'intégration à envoyer au Membre 1

Indiquer : imports des 4 écrans, `ThemeController` à brancher sur
`ChangeNotifierProvider` + `EasyChatApp(themeMode: ...)`, `LanguageController` à
fournir via `Provider`, et le fait que `initialRoute` doit passer à `/login`
quand ton module est fusionné.

---

## MEMBRE 3 — Fil d'actualité

**Branche** : `feature/membre-3-feed`
**Dossiers autorisés** : `lib/features/feed/`, `test/feed_test.dart`.

### Objectif

Fil multilingue (10 langues) avec publications texte/vocal, traduction affichée, likes, création
de post. Fonctionne **d'abord avec `SampleData`**, sans attendre les autres.

### Étapes à donner à l'assistant IA

1. `lib/features/feed/feed_service.dart` — classe `FeedService` :
   - `Stream<List<SocialPost>> watchPosts()` :
     `FirebaseFirestore.instance.collection(SocialPost.collectionName).orderBy('createdAt', descending: true).snapshots()`
     → `SocialPost.fromFirestore` ; en cas d'erreur ou si la liste est vide,
     retourner `SampleData.posts` (fallback mock).
   - `Future<SocialPost> createPost({required String text, required AppUser author, AppLanguage? language, bool voice = false})`
     : doc id généré par Firestore, `originalLang = language ?? author.preferredLang`,
     `targetLang = originalLang.other`, `type = voice ? PostType.voice : PostType.text`,
     `translatedText = null` (sera rempli par le Membre 6 plus tard),
     `createdAt = DateTime.now()`.
   - `Future<void> toggleLike({required SocialPost post, required String uid})`
     : ajoute/retire `uid` dans `likedBy`, `update` avec la map.
2. `lib/features/feed/feed_screen.dart` → `class FeedScreen extends StatefulWidget`
   avec paramètres optionnels :
   `AppUser? viewer` (défaut `SampleData.me`),
   `Future<void> Function(String text, AppLanguage lang)? onSpeak`
   (lecture TTS injectée par le Membre 1 ; si `null`, bouton ▶ désactivé).
   - `AppBar` « EasyChat » + bouton « Nouveau post » → `/post/create`.
   - `ListView` de cartes : avatar à initiales, nom, date relative (`intl`),
     bulle **Original** + bulle **Traduction** (via `post.textFor(viewerLang)`),
     bouton ❤︎ avec `likeCount`, bouton ▶ pour `type == voice`.
   - Sélecteur `AppLanguage.values` pour la langue d'affichage (utilise `LanguageController`
     si disponible via `Provider`, sinon état local). Le fil contient uniquement des publications, jamais de messages privés.
   - `StreamBuilder` sur `FeedService.watchPosts()`, fallback `SampleData.posts`.
3. `lib/features/feed/post_create_screen.dart` → `class PostCreateScreen extends StatefulWidget`
   avec `String? initialVoiceTranscript` optionnel :
   - champ de texte multiligne, compteur de caractères, sélecteur de langue,
     bouton micro (déclenche une callback `Future<String?> Function()? onVoiceInput`
     fournie plus tard par le Membre 5) ;
   - bouton « Publier » appelle `FeedService.createPost`, puis `Navigator.pop`.
4. `test/feed_test.dart` : widget test qui pompe `FeedScreen` avec les mock et
   vérifie qu'un texte de `SampleData.posts` est affiché ; test de `likeCount`.

### Message d'intégration à envoyer au Membre 1

Indiquer : `FeedScreen({viewer, onSpeak})`, `PostCreateScreen({initialVoiceTranscript, onVoiceInput})`,
et que `onSpeak` doit être branché sur `VoiceService.speak` (Membre 5).

---

## MEMBRE 4 — Messagerie / UI conversationnelle

**Branche** : `feature/membre-4-chat`
**Dossiers autorisés** : `lib/features/chat/`, `lib/features/call/ui/`, `test/chat_test.dart`.

### Objectif

Liste de conversations, bulles de chat traduites, saisie texte et micro,
interface d'appel vocal. Fonctionne **d'abord avec `SampleData`**, sans attendre
les services des Membres 5 et 6.

### Étapes à donner à l'assistant IA

1. `lib/features/chat/chat_service.dart` — classe `ChatService` :
   - `Stream<List<ChatMessage>> watchMessages(String conversationId)` :
     collection `messages` filtrée par `conversationId`, triée par `createdAt`,
     avec fallback `SampleData.messages` si vide ou erreur.
   - `Future<void> sendMessage(ChatMessage message, {bool intro = false})` : doc id généré,
     `set(message.copyWith(id: ref.id, createdAt: DateTime.now()).toMap())`.
     Vérifie la règle du message unique via `FriendService.requestBetween`,
     sauf si `intro: true` (création de la demande).
2. `lib/features/chat/conversations_screen.dart` → `class ConversationsScreen extends StatefulWidget`
   (`AppUser? viewer`, `FriendService?`, `ChatService?`) : recherche par nom/e-mail, liste issue de `SampleData.users` (sauf `me`),
   avatar à initiales, dernière conversation, tap →
   `Navigator.of(context).pushNamed(AppRoutes.chat, arguments: user.id)`.
3. `lib/features/chat/chat_screen.dart` → `class ChatScreen extends StatefulWidget` :
   - `String conversationId` (défaut `'c1'`), `AppUser? viewer`,
     `Future<String?> Function()? onVoiceInput`,
     `Future<void> Function(String text, AppLanguage lang)? onSpeak`.
   - `AppBar` avec le nom de l’autre personne (chaque côté voit le nom du pair)
     + badge de langue (`lang.shortCode`).
   - `StreamBuilder` sur `watchMessages(conversationId)` + fallback mock.
   - Bulles alignées à droite pour `senderId == viewer.id`, à gauche sinon ;
     texte via `message.textFor(viewer.preferredLang)` ;
     petit badge «原文 / traduit» ; bouton ▶ pour `message.isVoice`.
   - Bandeau d’info : « 1 message avant ajout » si la relation n’est pas `friends`,
     verrouillage via `ChatLockedException`.
   - Barre de saisie : `TextField`, bouton envoyer, bouton micro qui appelle
     `onVoiceInput` ; si le résultat n'est pas `null`, crée un `ChatMessage`
     avec `type = MessageType.voice` et `originalText = transcription`.
   - Ne jamais afficher de lecteur audio (`audioUrl` reste `null`).
4. `lib/features/call/ui/call_screen.dart` → `class CallScreen extends StatefulWidget`
   (`VoidCallback? onEndCall`) :
   - grand avatar à initiales, noms et badges des langues des participants, chronomètre simple,
     zone de transcription en direct (texte), boutons micro/coupure/haut-parleur
     et « Raccrocher » qui appelle `onEndCall` puis `Navigator.pop`.
   - **Aucun import** du Membre 6 : l'état arrive plus tard via un callback
     ou sera branché par le Membre 1.
5. `test/chat_test.dart` : widget test qui vérifie l'affichage de
   `SampleData.messages` et l'alignement des bulles.

### Message d'intégration à envoyer au Membre 1

Indiquer : `ConversationsScreen({viewer, friendService, chatService})`,
`ChatScreen({conversationId, viewer, peerId, peerName, friendService, onVoiceInput, onSpeak})`,
`CallScreen({onEndCall})`, et que `AppRoutes.chat` doit accepter une `Map`
`{conversationId, peerId, peerName}`.

---

## MEMBRE 5 — Moteur vocal (STT / TTS)

**Branche** : `feature/membre-5-voice`
**Dossiers autorisés** : `lib/services/voice/`, `test/voice_test.dart`.

### Objectif

Fournir un service vocal unique respectant **exactement** les signatures du
bloc 0.11. Pas d'upload, pas de Firebase Storage.

### Étapes à donner à l'assistant IA

1. `lib/services/voice/voice_service.dart` — `class VoiceService` avec :
   - `requestMicrophonePermission()` → `Permission.microphone.request().isGranted`
     via `permission_handler` ; retourne `false` si refus définitif.
   - `listenAndTranscribe(AppLanguage language)` →
     `speech_to_text` (`SpeechToText`), locale `language.localeCode` (10 langues)
      (ex. `fr_FR`, `zh_CN`, `ko_KR`), écoute **une seule phrase**, retourne le texte reconnu
     ou `null` si annulé / aucun résultat ; toujours `stop()` en fin.
   - `speak(String text, {required AppLanguage language})` →
     `flutter_tts` (`FlutterTts`), `setLanguage(language.localeCode)`, débit
     légèrement ralenti, `await speak(text)` ; gérer le cas liste vide.
   - `stopSpeaking()` → `flutterTts.stop()`, utilisé à la fin d'un appel.
   - Constructeur sans paramètre obligatoire (Membre 1 : `final voice = VoiceService();`).
   - Pas de champ `audioUrl` rempli ; aucun fichier envoyé sur Firebase.
2. (Optionnel) `lib/services/voice/local_recorder.dart` : enregistrement
   temporaire local via `path_provider` uniquement pour un aperçu, **jamais uploadé**.
3. `test/voice_test.dart` : tester une fonction pure de mapping de locale
   (ex. mapping de locale pour plusieurs langues, dont `zh_CN`/`ko_KR`) et le comportement
   « texte vide → pas de TTS » avec `mocktail`.

### Message d'intégration à envoyer au Membre 1

Indiquer l'import `package:easy_chat/services/voice/voice_service.dart`, le nom
`VoiceService`, et que `speak` doit être passé à `FeedScreen.onSpeak` et
`ChatScreen.onSpeak`, `listenAndTranscribe` à `onVoiceInput`.

---

## MEMBRE 6 — Traduction / Appel / Tests

**Branche** : `feature/membre-6-translation-call`
**Dossiers autorisés** : `lib/services/translation/`, `lib/features/call/`
(**sauf** `lib/features/call/ui/` réservé au Membre 4), `test/translation_test.dart`.

### Objectif

Traduire gratuitement FR↔EN, gérer l'état d'un appel traduit dans Firestore,
écrire les tests. Ne pas dépendre du code du Membre 5 ( injection de callback ).

### Étapes à donner à l'assistant IA

1. `lib/services/translation/translation_service.dart` — `class TranslationService`
   avec constructeur `TranslationService({http.Client? client})` (facilite les tests) :
   - `Future<String> translate(String text, {required AppLanguage from, required AppLanguage to})`
     via un service gratuit sans clé, par exemple
     `https://api.mymemory.translated.net/get?q=<encodé>&langpair=fr|en`.
     Encoder avec `Uri.encodeQueryComponent`, parser `responseData.translatedText`.
   - **Retourne `text` intact** en cas d'erreur réseau, timeout, HTTP ≠ 200 ou
     JSON invalide (jamais d'exception vers l'UI).
   - Si `from == to`, retourner `text` directement.
2. `lib/features/call/models/call_state.dart` — `enum CallPhase` et `class
   CallState` exactement comme dans le bloc 0.11, avec `toMap()` / `fromMap()` /
   `fromFirestore()` (collection `calls/{callId}`).
3. `lib/features/call/call_service.dart` — `class CallService` :
   - `typedef Transcribe = Future<String?> Function(AppLanguage language);`
     et constructeur `CallService({Transcribe? transcribe})` (callback injecté
     par le Membre 1 ; `null` = pas de saisie vocale).
   - `Stream<CallState> watchCall(String callId)` →
     `FirebaseFirestore.instance.collection('calls').doc(callId).snapshots()`
     → `CallState.fromFirestore` ; état initial `CallPhase.idle`.
   - `startTranslatedCall({required String callId, required AppLanguage myLanguage})`
     : écrit `phase: active`, `myLanguage`, `remoteLanguage: myLanguage.other`,
     `updatedAt`; si `transcribe` est fourni, appelle-le, traduit le résultat
     avec `TranslationService.translate` et stocke `localText`.
   - `endCall(String callId)` : écrit `phase: ended`.
   - Les règles Firestore permettent la lecture/écriture de `calls/{callId}`
     à tout utilisateur connecté.
4. `test/translation_test.dart` : avec `mocktail`, simuler un `http.Client`
   qui renvoie une traduction valide, puis un autre qui lève une exception ;
   vérifier le fallback vers le texte original et le cas `from == to`.
5. (Optionnel) `test/call_state_test.dart` : test de `toMap` / `fromMap`.

### Message d'intégration à envoyer au Membre 1

Indiquer les imports de `TranslationService`, `CallService`, `CallState`, et que
`CallService({transcribe: voice.listenAndTranscribe})` doit être utilisé à
l'intégration.

---

## PROMPT GÉNÉRIQUE À COLLER DANS L'ASSISTANT IA

```text
Tu es l'assistant de développement du Membre N sur le projet Flutter EasyChat.
Je te colle toute la fiche d'équipe ci-dessous. Lis le BLOC 0 (contexte commun)
puis UNIQUEMENT la section « MEMBRE N ». Ignore les autres membres.

Ta mission :
1. Donne-moi la liste exacte des fichiers à créer, dans l'ordre.
2. Pour chaque fichier, donne le code complet, prêt à copier, avec les imports
   corrects (package:easy_chat/...).
3. Explique brièvement chaque étape et les commandes à lancer
   (flutter pub get, dart format, flutter analyze, flutter test, git ...).
4. Respecte STRICTEMENT : les signatures du bloc 0.11, les modèles existants,
   les dossiers autorisés, l'absence de Firebase Storage, le thème clair/sombre,
   le fallback mock quand l'utilisateur n'est pas connecté.
5. Ne modifie jamais lib/app.dart, lib/main.dart, lib/core/**, lib/models/**,
   lib/theme/**, pubspec.yaml ni la configuration Firebase.
6. Termine par le « message d'intégration » à envoyer au Membre 1 :
   imports, noms de classes/widgets, paramètres et callbacks attendus.

[COLLE ICI TOUT LE CONTENU DE CE FICHIER]
```

---

## Pour le Membre 1 (intégration finale)

Quand tous les modules sont fusionnés dans `dev` :

1. Ajouter les `Provider` (`LanguageController`, `ThemeController`, `VoiceService`,
   `TranslationService`, `CallService`) dans `main.dart`.
2. Passer `themeMode` depuis `ThemeController` à `EasyChatApp`.
3. Remplir le map `routes` de `EasyChatApp` avec les écrans reçus :
   `/login`, `/register`, `/profile`, `/settings`, `/feed`, `/post/create`,
   `/conversations`, `/chat`, `/call`.
4. Remplacer `initialRoute` par `/login` (ou `/feed` si déjà connecté).
5. Brancher les callbacks : `onSpeak` → `VoiceService.speak`,
   `onVoiceInput` → `VoiceService.listenAndTranscribe`,
   `transcribe` de `CallService` → `VoiceService.listenAndTranscribe`.
6. Relancer `flutter analyze` + `flutter test`, puis PR vers `main`.
