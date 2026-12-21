import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../../core/enums/app_enums.dart';
import '../../core/mock/sample_data.dart';
import '../../core/routes.dart';
import '../../models/app_user.dart';
import '../../models/social_post.dart';
import 'feed_service.dart';

/// Contrat minimal attendu du contrôleur de langue fourni par le Membre 2.
abstract class FeedLanguageController {
  AppLanguage get language;
  Future<void> setLanguage(AppLanguage value);
}

/// Fil d'actualité FR ↔ EN, avec repli immédiat sur les données fictives.
class FeedScreen extends StatefulWidget {
  const FeedScreen({
    super.key,
    this.viewer,
    this.onSpeak,
    this.languageController,
    required this.feedService,
  });

  final AppUser? viewer;
  final Future<void> Function(String text, AppLanguage lang)? onSpeak;

  /// Contrôleur du Membre 2. `null` = l'écran gère la langue localement.
  final FeedLanguageController? languageController;
  final FeedService feedService;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  @override
  void initState() {
    super.initState();
    // Charge les tables de dates nécessaires aux deux locales de l'application.
    initializeDateFormatting('fr_FR');
    initializeDateFormatting('en_US');
  }

  late AppLanguage _localLanguage =
      widget.viewer?.preferredLang ?? SampleData.me.preferredLang;

  AppLanguage get _viewerLanguage =>
      widget.languageController?.language ?? _localLanguage;

  bool _likedByViewer(SocialPost post) =>
      post.likedBy.contains(widget.viewer?.id ?? SampleData.me.id);

  Future<void> _toggleLike(SocialPost post) async {
    final uid = widget.viewer?.id ?? SampleData.me.id;
    try {
      await widget.feedService.toggleLike(post: post, uid: uid);
    } catch (_) {
      // Le mode démo reste utilisable si Firestore n'est pas disponible.
    }
  }

  Future<void> _changeLanguage(AppLanguage language) async {
    final controller = widget.languageController;
    if (controller != null) {
      await controller.setLanguage(language);
      return;
    }
    setState(() => _localLanguage = language);
  }

  @override
  Widget build(BuildContext context) {
    final currentLanguage = _viewerLanguage;

    return Scaffold(
      appBar: AppBar(
        title: const Text('EasyChat'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: _LanguageToggle(
              language: currentLanguage,
              onChanged: _changeLanguage,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.of(context).pushNamed(AppRoutes.postCreate),
        child: const Icon(Icons.add_rounded),
      ),
      body: StreamBuilder<List<SocialPost>>(
        stream: widget.feedService.watchPosts(),
        initialData: SampleData.posts,
        builder: (context, snapshot) {
          final posts = snapshot.data ?? SampleData.posts;
          if (posts.isEmpty) {
            return const Center(
              child: Text('Aucune publication pour le moment.'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: posts.length,
            separatorBuilder: (_, _) => const SizedBox(height: 4),
            itemBuilder: (context, index) => _PostCard(
              post: posts[index],
              viewerLanguage: currentLanguage,
              liked: _likedByViewer(posts[index]),
              onLike: () => _toggleLike(posts[index]),
              onSpeak:
                  widget.onSpeak == null || posts[index].type != PostType.voice
                  ? null
                  : (text, lang) => widget.onSpeak!(text, lang),
            ),
          );
        },
      ),
    );
  }
}

class _LanguageToggle extends StatelessWidget {
  const _LanguageToggle({required this.language, required this.onChanged});

  final AppLanguage language;
  final Future<void> Function(AppLanguage value) onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SegmentedButton<AppLanguage>(
      segments: const [
        ButtonSegment(value: AppLanguage.fr, label: Text('FR')),
        ButtonSegment(value: AppLanguage.en, label: Text('EN')),
      ],
      selected: {language},
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      onSelectionChanged: (selection) => onChanged(selection.first),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({
    required this.post,
    required this.viewerLanguage,
    required this.liked,
    required this.onLike,
    this.onSpeak,
  });

  final SocialPost post;
  final AppLanguage viewerLanguage;
  final bool liked;
  final VoidCallback onLike;
  final Future<void> Function(String text, AppLanguage lang)? onSpeak;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final date = post.createdAt == null
        ? ''
        : DateFormat.yMMMd(
            viewerLanguage == AppLanguage.fr ? 'fr_FR' : 'en_US',
          ).format(post.createdAt!);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  foregroundColor: scheme.onPrimaryContainer,
                  child: Text(_initials(post.authorName)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.authorName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (date.isNotEmpty)
                        Text(
                          date,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
                Chip(
                  label: Text(
                    post.originalLang.code.toUpperCase(),
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Bubble(
              label: 'Original',
              text: post.originalText,
              color: scheme.surfaceContainerHighest,
            ),
            const SizedBox(height: 8),
            _Bubble(
              label: 'Traduction',
              text: post.textFor(viewerLanguage),
              color: scheme.primaryContainer,
              foreground: scheme.onPrimaryContainer,
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                IconButton(
                  onPressed: onLike,
                  icon: Icon(
                    liked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: liked ? scheme.error : null,
                  ),
                  tooltip: liked ? "Retirer le j'aime" : 'J’aime',
                ),
                Text('${post.likeCount}'),
                const Spacer(),
                if (post.type == PostType.voice)
                  IconButton(
                    onPressed: onSpeak == null
                        ? null
                        : () => onSpeak!(post.originalText, post.originalLang),
                    icon: const Icon(Icons.play_circle_outline_rounded),
                    color: scheme.primary,
                    tooltip: 'Écouter la traduction',
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _initials(String name) => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => part[0].toUpperCase())
      .join();
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.label,
    required this.text,
    required this.color,
    this.foreground,
  });

  final String label;
  final String text;
  final Color color;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final effectiveForeground = foreground ?? scheme.onSurface;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: effectiveForeground.withValues(alpha: 0.75),
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            text,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: effectiveForeground),
          ),
        ],
      ),
    );
  }
}
