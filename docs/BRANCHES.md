# Branches — guide de l'équipe

Dépôt : https://github.com/Tychique11/EasyChat (public, obligatoire pour avoir
les protections de branches gratuitement).

## État actuel (déjà fait par le Membre 1)

Toutes les branches sont **déjà créées sur GitHub** et pointent sur la base
commune (commit `51fabb5`). Tu n'as donc qu'à les récupérer, pas à les créer.

| Branche | Rôle | Protection |
|---|---|---|
| `main` | stable (contient toute la base) | PR obligatoire + 1 validation, admins inclus |
| `dev` | intégration (contient toute la base) | PR obligatoire + 1 validation, admins inclus |
| `feature/membre-1-base` | travail du Membre 1 | libre |
| `feature/membre-2-auth-profil` | Auth / Profil / Langue | libre |
| `feature/membre-3-feed` | Fil d'actualité | libre |
| `feature/membre-4-chat` | Messagerie / UI conversationnelle | libre |
| `feature/membre-5-voice` | Moteur vocal (STT / TTS) | libre |
| `feature/membre-6-translation-call` | Traduction / Appel / Tests | libre |

## Première installation (une seule fois)

```bash
git clone https://github.com/Tychique11/EasyChat.git
cd EasyChat
flutter pub get
flutter analyze
flutter test
```

Ensuite, **un seul membre par branche** :

```bash
# Remplace <N> et le suffixe par les tiens
git checkout feature/membre-<N>-<suffixe>
git pull origin feature/membre-<N>-<suffixe>
```

Exemples :

```bash
# Membre 2
git checkout feature/membre-2-auth-profil

# Membre 3
git checkout feature/membre-3-feed

# Membre 4
git checkout feature/membre-4-chat

# Membre 5
git checkout feature/membre-5-voice

# Membre 6
git checkout feature/membre-6-translation-call
```

Si tu as déjà un dossier local, commence par `git fetch origin` puis le
`git checkout ...` ci-dessus.

## Rappel des règles

- Ne **jamais** faire `git commit` directement sur `main` ou `dev` (protection active).
- Travailler uniquement dans son dossier `lib/features/...` ou `lib/services/...`.
- Avant sa PR : `flutter analyze` et `flutter test`.
- PR vers `dev`, **1 validation d'un collègue** minimum, conversations résolues.
- Pour récupérer le travail d'un collègue sans attendre sa PR :
  ```bash
  git fetch origin
  git checkout -b test-membre-3 origin/feature/membre-3-feed
  ```

## Vérifier les protections

```bash
# Depuis un terminal avec git : une push directe sur dev doit être refusée
git checkout dev
git push
# remote: GH006: Protected branch update failed
```
