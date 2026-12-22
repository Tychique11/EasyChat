# Firebase — EasyChat (déjà configuré par le Membre 1)

Rien à installer pour les autres membres : `flutter pub get` suffit.

## État réel

- **Projet** : `easychat-tychique-2026` — plan **Spark** (gratuit, aucune CB).
- **Console** : https://console.firebase.google.com/project/easychat-tychique-2026/overview
- **Authentication** : fournisseur *Adresse e-mail/mot de passe* activé ✅.
- **Firestore** : base `(default)`, région `eur3`, règles `firestore.rules` déployées ✅.
- **Applications** :
  - Android `com.easychat.easy_chat` → `android/app/google-services.json`
  - iOS `com.easychat.easyChat` → `ios/Runner/GoogleService-Info.plist`
- **Config Dart** : `lib/firebase_options.dart` (`DefaultFirebaseOptions.currentPlatform`),
  utilisé par `lib/core/bootstrap.dart`.

## Pourquoi pas Firebase Storage

Depuis le 3 février 2026, Cloud Storage for Firebase exige le forfait **Blaze**
avec un compte de facturation. On reste sur **Spark** : le vocal est transmis
sous forme de **texte transcrit et traduit**, puis lu avec `flutter_tts`.

- `firebase_storage` a été retiré de `pubspec.yaml`.
- Les champs `audioUrl`, `photoUrl` et `authorPhotoUrl` restent `null`.
- `storage.rules` est conservé comme référence mais n'est pas déployé.
- Les avatars sont des initiales.

Voir le détail dans [CONTRATS.md](CONTRATS.md), section 6.

## Collections et règles

Collections : `users`, `posts`, `messages`, `friendships`, `calls`.

Règles déployées (`firestore.rules`) : lecture réservée aux utilisateurs
connectés ; écriture de `users/{uid}` par son propriétaire, de `posts/{postId}`
par son auteur (`authorId`), de `messages/{messageId}` par son expéditeur
(`senderId`) ; `friendships/{pairId}` accessible en lecture/écriture aux deux
`participants` ; `calls/{callId}` accessible aux utilisateurs connectés.

La collection `friendships` utilise une clé stable `uidA|uidB` (ids triés). Le
champ `introMessage` mémorise le message unique autorisé avant l’amitié. Sa
présence verrouille les envois suivants jusqu’à ce que `status` passe à `friends`.

Tant que l'auth du Membre 2 n'est pas fusionnée, les écrans des Membres 3/4
doivent retomber sur `SampleData` (voir `lib/core/mock/sample_data.dart`).

## Redéployer les règles (Membre 1 uniquement)

```bash
firebase deploy --only firestore:rules --project easychat-tychique-2026 --force
```

## Vérification locale

```bash
flutter pub get
flutter analyze
flutter test
flutter run     # sur appareil ou émulateur
```
