# Mise en place Firebase — EasyChat

Firebase est le backend de l'application : **Auth** (inscription/connexion),
**Firestore** (posts, messages, états d'appel) et **Storage** (fichiers audio).
Les fichiers de configuration sont des identifiants **publics** côté client :
ils peuvent être commités et partagés avec l'équipe. Les vraies protections se
font dans les règles de sécurité et dans la console Firebase.

## Projet déjà créé (Membre 1)

- **Projet** : `easychat-tychique-2026`
- **Console** : https://console.firebase.google.com/project/easychat-tychique-2026/overview
- **Android** : `com.easychat.easy_chat` → `android/app/google-services.json`
- **iOS** : `com.easychat.easyChat` → `ios/Runner/GoogleService-Info.plist`
- **Firestore** : base `(default)`, région `eur3` (Europe)
- **Storage** : **non utilisé** (voir ci-dessous)

Fournisseur activé : **Authentication → Adresse e-mail/mot de passe** ✅.

> Pourquoi pas Storage ? Depuis le 3 février 2026, Cloud Storage for Firebase
> exige le forfait Blaze avec compte de facturation. On reste donc sur **Spark**
> (100 % gratuit) : la voix est transmise sous forme de texte transcrit et
> traduit, puis lue avec `flutter_tts`. Le paquet `firebase_storage` a été retiré
> de `pubspec.yaml`. Les fichiers `storage.rules` / `firebase.json` ne sont pas
> déployés.

## 1. Créer le projet

1. Va sur https://console.firebase.google.com/ avec ton compte Google.
2. **Ajouter un projet** → nom `EasyChat` (Firebase choisit un ID unique, ex. `easychat-xxxxx`).
3. Google Analytics : **désactive** pour simplifier.
4. Crée le projet.

## 2. Ajouter les applications

### Android
1. Dans la page du projet, clique sur l'icône Android.
2. Nom du package Android : `com.easychat.easy_chat`
   (déjà défini dans `android/app/build.gradle.kts`).
3. Télécharge `google-services.json` et dépose-le dans **`android/app/`**.
4. Le plugin Gradle est déjà ajouté dans `android/app/build.gradle.kts` et
   `android/settings.gradle.kts` : rien d'autre à faire.

### iOS
1. Clique sur **Ajouter une application** → iOS.
2. Bundle ID : `com.easychat.easyChat`
   (déjà défini dans `ios/Runner.xcodeproj/project.pbxproj`).
3. Télécharge `GoogleService-Info.plist` et dépose-le dans **`ios/Runner/`**
   (et coche « Add to target Runner » si Xcode s'ouvre).
4. Le projet Flutter 3.44 utilise Swift Package Manager pour les plugins iOS :
   pas de `Podfile` à créer manuellement.

## 3. Activer les services

Dans **Construire** (ou *Build*) :

- **Authentication** → activer → onglet *Méthodes de connexion* → **Adresse e-mail/mot de passe**.
  (Google en option plus tard, Membre 2.)
- **Firestore Database** → base déjà créée en région `eur3`. Vérifie les règles (`firestore.rules`).
- **Storage** → activer → mêmes règles de région que Firestore.

Collections prévues (contrats dans `docs/CONTRATS.md`) :
`users`, `posts`, `messages`, `calls`.

## 4. Générer `firebase_options.dart`

```bash
dart pub global activate flutterfire_cli
$env:Path += ";$env:LOCALAPPDATA\Pub\Cache\bin"
flutterfire configure --project=easychat-tychique-2026 --platforms=android,ios
```

Cela crée `lib/firebase_options.dart` avec `DefaultFirebaseOptions.currentPlatform`.
Le Membre 1 met alors à jour `lib/core/bootstrap.dart` pour l'utiliser :

```dart
import '../firebase_options.dart';
await Firebase.initializeApp(
  options: DefaultFirebaseOptions.currentPlatform,
);
```

## 5. Règles de sécurité (développement)

Les fichiers `firestore.rules` et `storage.rules` à la racine du projet sont des
règles de départ : accès réservé aux utilisateurs connectés, et chaque membre ne
modifie que ses propres données. À durcir avant la démo.

## 6. Partage avec l'équipe

```bash
git add android/app/google-services.json ios/Runner/GoogleService-Info.plist lib/firebase_options.dart
git commit -m "chore(firebase): add client configuration"
git push
```

Les autres membres font simplement `git checkout dev && git pull`.

## 7. Vérification

```bash
flutter pub get
flutter analyze
flutter test
flutter run     # sur téléphone/émulateur
```

Tu dois voir dans la console : `[EasyChat] Firebase initialisé`.
Si tu vois `Firebase non initialisé`, vérifie les deux fichiers de config et
que les bundle/package IDs correspondent exactement.
