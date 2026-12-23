# EasyChat push worker (Cloudflare Workers)

Ce Worker transmet les notifications FCM sans Firebase Cloud Functions ni Firebase Storage. Le code du Worker ne contient aucune clé. La clé privée du compte de service et la clé Web Firebase sont des secrets Cloudflare, jamais des variables Flutter ni des fichiers Git.

## Ce que le Worker vérifie

- Le jeton Firebase ID du demandeur avec Firebase Authentication `accounts:lookup`.
- Pour un message, le propriétaire du message et la paire `conversationId` / destinataire avant de lire les tokens FCM du destinataire.
- Pour un appel, le propriétaire de l'appel, l'offre WebRTC et le destinataire avant d'envoyer un message FCM data-only haute priorité.
- Les tokens sont lus depuis `users/{uid}/fcmTokens`. L'application doit donc avoir ouvert une session et avoir écrit son token.

## Mise en place (à faire dans tes comptes)

1. Dans Firebase Console, vérifie que **Cloud Messaging** et **Authentication** sont activés. Le projet reste sur Spark : aucune Cloud Function, aucun Storage et aucun déploiement de règles n'est déclenché par cette configuration.
2. Dans Google Cloud Console pour `easychat-tychique-2026`, active **Firebase Cloud Messaging API**. Crée un compte de service dédié, puis accorde-lui seulement les rôles nécessaires : **Firebase Cloud Messaging Admin** et **Cloud Datastore User**. Télécharge sa clé JSON temporairement ; ne l'envoie pas et ne la place pas dans le dépôt.
3. Installe Wrangler (`npm install --global wrangler`), puis connecte-toi : `wrangler login`.
4. Depuis `cloudflare/push-worker`, déploie le Worker : `wrangler deploy`.
5. Enregistre les deux secrets dans Cloudflare (Wrangler les demande sans les ajouter au dépôt) :
   - `wrangler secret put FIREBASE_CLIENT_EMAIL` — la valeur `client_email` du JSON de service.
   - `wrangler secret put FIREBASE_PRIVATE_KEY` — la valeur `private_key` du JSON. Le Worker gère les `\n` échappés.

   Le Worker vérifie lui-même la signature RS256 des Firebase ID tokens à l'aide des clés publiques Google ; aucune clé Web/API Firebase n'est requise.
6. Supprime ensuite le JSON téléchargé et vide la corbeille. Ne poste jamais la clé privée dans une conversation, un ticket ou Git.
7. Copie l'URL `https://easychat-push.<ton-compte>.workers.dev/` dans la compilation Android :

   ```powershell
   flutter build apk --release --target-platform android-arm64 `
     --dart-define=PUSH_WORKER_URL=https://easychat-push.<ton-compte>.workers.dev/
   ```

   Le `--dart-define` est une URL publique, pas une clé. Ne remplace pas le fichier `firebase_options.dart` par des secrets.
8. Installe cette APK sur deux appareils, connecte deux comptes, accepte les permissions de notifications, puis teste message et appel entrant en premier plan, application en arrière-plan et application arrêtée. Un appel entrant plein écran dépend également de l'autorisation Android « afficher en plein écran » (Android 14+).

Le Worker gratuit et FCM sont prévus pour rester sans frais au niveau de leurs quotas gratuits. Les lectures Firestore du Worker restent soumises aux quotas Spark du projet ; surveille les quotas. Ne passe pas à Blaze sans décision explicite.

## Déploiement ultérieur

Le Worker est indépendant de Firebase Functions. Les règles Firestore de l'application doivent cependant autoriser chaque utilisateur à écrire/lire uniquement ses propres documents `fcmTokens` ; les règles dédiées sont ajoutées dans la Phase 6. Tant que les règles resserrées ne sont pas déployées, ne considère pas l'accès Firestore comme sécurisé.
