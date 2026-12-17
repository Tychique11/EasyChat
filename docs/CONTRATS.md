# Contrats techniques EasyChat

> Objectif : personne n'attend le code d'un autre pour avancer. Ces signatures
> sont **fixées maintenant** ; les Membres 5 et 6 confirment les leurs dès que
> possible (message court dans le canal équipe).

## 1. Enums communs (`lib/core/enums/app_enums.dart`)

| Enum | Valeurs | Codes Firestore |
|---|---|---|
| `AppLanguage` | `fr`, `en` | `'fr'`, `'en'` |
| `InteractionMode` | `text`, `voice` | `'text'`, `'voice'` |

Extensions utiles : `lang.code`, `lang.localeCode` (`fr_FR` / `en_US`),
`lang.displayName`, `lang.other`, `AppLanguageX.fromCode(...)`.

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

## 3. Routes (`lib/core/routes.dart`)

`/` `/login` `/register` `/profile` `/settings` `/feed` `/post/create`
`/conversations` `/chat` `/call`.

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
