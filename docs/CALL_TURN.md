# Appels EasyChat : TURN et vérifications micro

## Serveur TURN (identifiants hors du code)

Les serveurs STUN publics ne suffisent pas derrière certains NAT/4G. EasyChat
ajoute automatiquement un serveur TURN lorsque les trois variables suivantes
sont fournies au build (jamais commitées) :

```bash
flutter run ^
  --dart-define=TURN_URL=turn:relay.exemple.com:3478,turns:relay.exemple.com:5349 ^
  --dart-define=TURN_USERNAME=utilisateur_turn ^
  --dart-define=TURN_CREDENTIAL=mot_de_passe_turn
```

Plusieurs URLs peuvent être séparées par des virgules. Sans ces variables,
seuls les STUN publics sont utilisés.

### Service gratuit proposé

- **Metered TURN** (https://www.metered.ca/tools/openrelay/) : offre TURN
  gratuite avec quota mensuel, utilisable avec `TURN_URL`, `TURN_USERNAME` et
  `TURN_CREDENTIAL` fournis par le tableau de bord.
- Alternative auto-hébergeable : **coturn** sur une petite VM, ou l'offre
  gratuite **Cloudflare Realtime TURN**.

Ne mettez jamais les identifiants TURN dans Git ni dans le code source.

## Vérifier sur téléphone qu'aucun micro ne reste actif

1. Passer un appel, raccrocher (ou refuser / laisser expirer après 40 s).
2. Ouvrir les réglages Android → **Confidentialité → Gestionnaire de
   confidentialité → Microphone** : EasyChat ne doit plus apparaître comme
   utilisation récente/en cours.
3. Vérifier aussi l'indicateur micro (point vert en haut de l'écran) : il doit
   disparaître dès la fin de l'appel, y compris après un refus de permission,
   une erreur de connexion ou un retour arrière.
4. Pendant l'appel, l'appelant entend une tonalité d'attente puis « Ça sonne… » ;
   l'appelé entend la sonnerie. Le chrono ne démarre qu'une fois l'appel
   décroché et la connexion WebRTC établie.
5. Bouton **Traduction** : activé, les sous-titres se mettent à jour et le TTS
   lit la traduction ; désactivé, la transcription s'arrête et le micro de
   transcription est libéré.
