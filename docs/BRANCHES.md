# Création des branches — guide à suivre

Dépôt : https://github.com/Tychique11/EasyChat (public, obligatoire pour avoir
les protections de branches gratuitement).

## État actuel (déjà fait par le Membre 1)

| Branche | Rôle | Protection |
|---|---|---|
| `main` | stable | PR obligatoire + 1 validation, admins inclus |
| `dev` | intégration | PR obligatoire + 1 validation, admins inclus |
| `feature/membre-1-base` | travail du Membre 1 | libre |

## Commandes à exécuter par chaque membre

À lancer **depuis le dossier du projet** (`cd D:\EasyChat`) dans VS Code.

### Membre 2 — Auth / Profil / Langue
```bash
git checkout dev
git pull origin dev
git checkout -b feature/membre-2-auth-profil
git push -u origin feature/membre-2-auth-profil
```

### Membre 3 — Fil d'actualité
```bash
git checkout dev
git pull origin dev
git checkout -b feature/membre-3-feed
git push -u origin feature/membre-3-feed
```

### Membre 4 — Messagerie / UI conversationnelle
```bash
git checkout dev
git pull origin dev
git checkout -b feature/membre-4-chat
git push -u origin feature/membre-4-chat
```

### Membre 5 — Moteur vocal (STT / TTS)
```bash
git checkout dev
git pull origin dev
git checkout -b feature/membre-5-voice
git push -u origin feature/membre-5-voice
```

### Membre 6 — Traduction / Appel / Tests
```bash
git checkout dev
git pull origin dev
git checkout -b feature/membre-6-translation-call
git push -u origin feature/membre-6-translation-call
```

## Rappel des règles

- Ne **jamais** faire `git commit` directement sur `main` ou `dev` (protection active).
- Travailler uniquement dans son dossier `lib/features/...` ou `lib/services/...`.
- Avant sa PR : `flutter analyze` et `flutter test`.
- PR vers `dev`, **1 validation d'un collègue** minimum.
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
