# Règles de collaboration — EasyChat

## Branches

- `main` : version stable, **jamais** de commit direct.
- `dev` : branche d'intégration, **jamais** de commit direct.
- Chaque membre travaille sur **sa** branche. **Toutes les branches sont déjà
  créées sur GitHub** (depuis `dev`, sur la base commune `51fabb5`) : il suffit
  de la récupérer, pas de la créer.

```bash
git fetch origin
git checkout feature/membre-1-base   # exemple pour le Membre 1
git pull origin feature/membre-1-base
```

Noms réservés :

| Membre | Branche |
|---|---|
| 1 | `feature/membre-1-base` (déjà créée et poussée) |
| 2 | `feature/membre-2-auth-profil` |
| 3 | `feature/membre-3-feed` |
| 4 | `feature/membre-4-chat` |
| 5 | `feature/membre-5-voice` |
| 6 | `feature/membre-6-translation-call` |

## Fusion

1. `git fetch origin` puis `git rebase origin/dev` sur sa branche.
2. `git push --force-with-lease` si le rebase a réécrit des commits.
3. Ouvrir une **Pull Request** vers `dev`.
4. **Au moins une validation** d'un autre membre est obligatoire.
5. La protection de branche bloque toute fusion sans review et tout push direct.

## Fichiers (pour limiter les conflits)

| Dossier | Propriétaire |
|---|---|
| `lib/theme/`, `lib/models/`, `lib/core/`, `lib/app.dart`, `lib/main.dart` | Membre 1 |
| `lib/features/auth/`, `lib/features/profile/`, `lib/features/settings/` | Membre 2 |
| `lib/features/feed/` | Membre 3 |
| `lib/features/chat/`, `lib/features/call/ui/` | Membre 4 |
| `lib/services/voice/` | Membre 5 |
| `lib/services/translation/`, `lib/features/call/` (hors `ui/`) | Membre 6 |

## Commandes utiles

```bash
flutter pub get
flutter analyze
flutter test
dart format lib test
```

Un collègue a besoin de ton code ? Tu pousses ta branche, il fait :
```bash
git fetch origin
git checkout -b feature/membre-X-travail origin/feature/ton-branch
```
