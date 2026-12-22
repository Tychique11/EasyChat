# Contrats techniques EasyChat

> Objectif : personne n'attend le code d'un autre pour avancer. Ces signatures
> sont **fixées maintenant** ; les Membres 5 et 6 confirment les leurs dès que
> possible (message court dans le canal équipe).

## 1. Enums communs (`lib/core/enums/app_enums.dart`)

| Enum | Valeurs | Codes Firestore |
|---|---|---|
| `AppLanguage` | `fr`, `en`, `es`, `de`, `it`, `pt`, `ar`, `zh`, `ja`, `ko` | `'fr'`, `'en'`, `'es'`, `'de'`, `'it'`, `'pt'`, `'ar'`, `'zh-CN'`, `'ja'`, `'ko'` |
| `InteractionMode` | `text`, `voice` | `'text'`, `'voice'` |

Extensions utiles : `lang.code` (code MyMemory/Firestore), `lang.localeCode`
(`fr_FR`, `en_US`, `zh_CN`, `ko_KR`, …), `lang.shortCode` (`FR`, `ZH`, …),
`lang.displayName`, `lang.other`, `AppLanguageX.fromCode(...)`.

`AppLanguage.values` est la source unique pour tous les sélecteurs : profil,
réglages, fil, messages, STT et TTS. Aucun sélecteur ne doit être limité à FR/EN.

## 2. Modèles (`lib/models/`)

Tous ont `fromMap`, `fromFirestore`, `toMap`, `copyWith` et `textFor(viewerLang)`.

### `AppUser` — collection `users/{uid}`
| Champ | Type | Défaut |
|---|---|---|
| `id` | `String` | obligatoire |
| `name` | `String` | obligatoire |
| `email` | `String` | obligatoire |
| `preferredLang` | `AppLanguage` | `fr` |
| `preferredMode` | `InteractionMode` | `text` |
| `photoUrl` | `String?` | `null` |
| `createdAt` | `DateTime?` | `null` |

### `ChatMessage` — collection `messages/{id}` (+ `conversationId`)
| Champ | Type | Défaut |
|---|---|---|
| `id` | `String` | obligatoire |
| `conversationId` | `String` | obligatoire |
| `senderId` | `String` | obligatoire |
| `senderName` | `String` | obligatoire |
| `originalText` | `String` | obligatoire |
| `translatedText` | `String?` | `null` |
| `originalLang` | `AppLanguage` | `fr` |
| `targetLang` | `AppLanguage` | `en` |
| `type` | `MessageType` (`text`/`voice`) | `text` |
| `audioUrl` | `String?` | `null` |
| `createdAt` | `DateTime?` | `null` |

### `SocialPost` — collection `posts/{id}`
| Champ | Type | Défaut |
|---|---|---|
| `id` | `String` | obligatoire |
| `authorId` | `String` | obligatoire |
| `authorName` | `String` | obligatoire |
| `authorPhotoUrl` | `String?` | `null` |
| `originalText` | `String` | obligatoire |
| `translatedText` | `String?` | `null` |
| `originalLang` | `AppLanguage` | `fr` |
| `targetLang` | `AppLanguage` | `en` |
| `type` | `PostType` (`text`/`voice`) | `text` |
| `audioUrl` | `String?` | `null` |
| `likedBy` | `List<String>` | `[]` |
| `createdAt` | `DateTime?` | `null` |

### `Friendship` — collection `friendships/{pairId}`

`pairId = pairId(uidA, uidB)` trie les deux ids et les joint avec `|` : la même
demande est « envoyée » chez l’un et « reçue » chez l’autre.

| Champ | Type | Défaut |
|---|---|---|
| `id` | `String` | `pairId(fromId, toId)` |
| `fromId` | `String` | obligatoire |
| `toId` | `String` | obligatoire |
| `participants` | `List<String>` | `[fromId, toId]` (requête Firestore `arrayContains`) |
| `status` | `FriendshipStatus` (`none`/`pending_sent`/`pending_received`/`friends`) | `none` |
| `introMessage` | `String?` | `null` — **marqueur du message unique avant amitié** |
| `createdAt` | `DateTime?` | `null` |
| `updatedAt` | `DateTime?` | `null` |

`statusFor(viewerId)` traduit le statut du point de vue du viewer ;
`peerIdOf(viewerId)` renvoie l’autre identifiant.

## 3. Routes (`lib/core/routes.dart`)

`/` `/login` `/register` `/profile` `/settings` `/feed` `/post/create`
`/conversations` `/notifications` `/chat` `/call`.

`/feed`, `/conversations` et `/notifications` ouvrent la même coque à 3 onglets
avec l’index respectif 0, 1 et 2. `/chat` reçoit soit un `String` (id de
conversation), soit une `Map` `{conversationId, peerId, peerName}` pour afficher
le nom de l’autre personne dans le titre.

## 4. Fournitures attendues (à confirmer par leurs auteurs)

### Membre 2 — langue active
```dart
AppLanguage currentLanguage;       // via Provider<AppLanguage>
InteractionMode currentMode;
```
### Membre 5 — moteur vocal
```dart
Future<bool> requestMicrophonePermission();
Future<String?> listenAndTranscribe(AppLanguage language); // null = annulé
Future<void> speak(String text, {required AppLanguage language});
Future<void> stopSpeaking();
```
### Membre 6 — traduction et appel
```dart
Future<String> translate(String text, {
  required AppLanguage from,
  required AppLanguage to,
}); // retourne le texte original en cas d'échec réseau

Stream<CallState> watchCall(String callId);
Future<void> startTranslatedCall({
  required String callId,
  required AppLanguage myLanguage,
});
```
`CallState` sera définie par le Membre 6 dans `lib/features/call/models/call_state.dart`.

### Amitié et messagerie (intégration)

```dart
// lib/features/friends/friend_service.dart
class FriendService {
  FriendService({FirebaseFirestore? firestore, bool demo = false});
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

`intro: true` est réservé à l’écran qui crée la demande : il écrit le message
d’introduction sans déclencher le verrou. Tout autre envoi vérifie
`requestBetween(...).introMessage` :

- relation absente → `recordIntroMessage(...)` crée la demande et enregistre
  le message ;
- `introMessage != null` et statut ≠ `friends` → `ChatLockedException` ;
- statut `friends` → conversation libre.

### Navigation et UI

`lib/features/shell/app_shell.dart` expose `AppShell({home, messages,
notifications, initialIndex})`. Les libellés sont **Accueil**, **Messages**,
**Notifications** ; les icônes sont des `CupertinoIcons` sous iOS (barre
translucide façon liquid glass) et des `NavigationDestination` Material 3 à
contours sous Android. Les autres plateformes utilisent le rendu Android.

Le fil (`FeedScreen`) ne contient que des `SocialPost`. Les `ChatMessage`
n’apparaissent que dans `ConversationsScreen` / `ChatScreen`. Le titre du chat
est `peerName` (ou le nom résolu depuis `SampleData` en démo), jamais le libellé
fixe « Discussion ».

## 5. Règle anti-blocage

Les Membres 3 et 4 utilisent des listes `mock` locales jusqu'à ce que les
services réels soient branchés. Ils ne modifient **ni** `models/`, **ni** `theme/`,
**ni** `app.dart` : ils créent leurs fichiers uniquement dans leur dossier
`lib/features/<module>/`.

## 6. Mode vocal sans Firebase Storage (choix gratuit)

Firebase Storage exige désormais le forfait Blaze (carte bancaire). On reste sur
**Spark** : les champs `audioUrl` restent `null` et le contenu vocal est transmis
comme **texte transcrit + traduit**, lu à voix haute via `flutter_tts`.

- Enregistrement local (Membres 5/4) : fichier temporaire via `path_provider`,
  jamais uploadé.
- `ChatMessage.originalText` / `translatedText` portent la transcription.
- `SocialPost.type = voice` déclenche le bouton ▶ TTS au lieu d'un lecteur audio.
- `photoUrl` / `authorPhotoUrl` restent `null` : avatars à initiales.
- Les règles `storage.rules` sont conservées comme référence mais non déployées.
