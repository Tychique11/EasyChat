import 'package:flutter/material.dart';

/// Écran d'accueil temporaire : vitrine de l'app pendant l'intégration.
///
/// Chaque tuile annonce le module livré par un membre. Aucun membre n'a besoin
/// de modifier ce fichier : le Membre 1 remplacera `home` dans `app.dart` à la
/// fusion finale.
class DevHome extends StatelessWidget {
  const DevHome({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    const modules = <_Module>[
      _Module(
        Icons.dynamic_feed_rounded,
        'Fil d’actualité',
        'Membre 3',
        'Posts texte & vocal, TTS',
      ),
      _Module(
        Icons.forum_rounded,
        'Messagerie',
        'Membre 4',
        'Bulles, traduction, micro',
      ),
      _Module(
        Icons.call_rounded,
        'Appel traduit',
        'Membre 6',
        'STT → Traduction → TTS',
      ),
      _Module(
        Icons.person_rounded,
        'Profil & langue',
        'Membre 2',
        'FR / EN, texte / vocal',
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [scheme.primary, scheme.tertiary],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: const BorderRadius.all(
                              Radius.circular(16),
                            ),
                          ),
                          child: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Text('EasyChat', style: theme.textTheme.headlineMedium),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Parlez sans barrière de langue.',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Français ↔ Anglais · messages et vocal',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.separated(
                itemCount: modules.length,
                separatorBuilder: (_, __) => const SizedBox(height: 2),
                itemBuilder: (context, index) {
                  final module = modules[index];
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: scheme.primaryContainer,
                        foregroundColor: scheme.onPrimaryContainer,
                        child: Icon(module.icon),
                      ),
                      title: Text(module.title),
                      subtitle: Text(module.description),
                      trailing: Chip(label: Text(module.owner)),
                    ),
                  );
                },
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                child: Text(
                  'Build de développement · branche dev',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Module {
  const _Module(this.icon, this.title, this.owner, this.description);

  final IconData icon;
  final String title;
  final String owner;
  final String description;
}
