import 'package:flutter/material.dart';

import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/widgets/auth_images.dart';

/// Onboarding en 3 pages, façon maquette : titre fort, pile de photos
/// inclinées, indicateur de pages et bouton plein en bas. « Passer » mène
/// directement à la connexion.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const List<_OnboardingPage> _pages = [
    _OnboardingPage(
      title: 'Parle sans frontières',
      subtitle:
          'La traduction vocale en temps réel, entre le français et l’anglais.',
      photo: AuthImages.onboardingCall,
      sidePhotos: [AuthImages.onboardingCafe, AuthImages.onboardingVideo],
      fallbackIcon: Icons.translate_rounded,
    ),
    _OnboardingPage(
      title: 'Des messages traduits',
      subtitle:
          'Écris en français, ton correspondant lit en anglais. Et inversement.',
      photo: AuthImages.onboardingVideo,
      sidePhotos: [AuthImages.onboardingChat, AuthImages.onboardingLaugh],
      fallbackIcon: Icons.forum_rounded,
    ),
    _OnboardingPage(
      title: 'Des appels vraiment traduits',
      subtitle:
          'Ta voix devient du texte, traduit puis lu à voix haute. Sans barrière.',
      photo: AuthImages.onboardingChat,
      sidePhotos: [AuthImages.onboardingLaugh, AuthImages.onboardingCall],
      fallbackIcon: Icons.call_rounded,
    ),
  ];

  final PageController _pageController = PageController();
  int _page = 0;

  bool get _isLast => _page == _pages.length - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _next() {
    if (_isLast) {
      _finish();
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _finish() {
    Navigator.of(context).pushReplacementNamed(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                  child: Row(
                    children: [
                      const Spacer(),
                      TextButton(
                        onPressed: _finish,
                        child: Text(
                          'Passer',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _pages.length,
                    onPageChanged: (value) => setState(() => _page = value),
                    itemBuilder: (context, index) {
                      final page = _pages[index];
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final height = (constraints.maxHeight * 0.62)
                                      .clamp(170.0, 280.0);
                                  return Center(
                                    child: _PageVisual(
                                      page: page,
                                      index: index,
                                      height: height,
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              page.title,
                              style: theme.textTheme.headlineMedium?.copyWith(
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              page.subtitle,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontSize: 15,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 4),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                _PageDots(count: _pages.length, index: _page),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                  child: FilledButton(
                    onPressed: _next,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(_isLast ? 'Commencer' : 'Suivant'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Visuel du carrousel : deux cartes photos inclinées derrière une carte
/// centrale, comme sur la maquette. Chaque carte garde un repli dégradé +
/// icône si l'asset image n'est pas disponible.
class _PageVisual extends StatelessWidget {
  const _PageVisual({
    required this.page,
    required this.index,
    required this.height,
  });

  final _OnboardingPage page;
  final int index;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palettes = <List<Color>>[
      [scheme.primary, scheme.tertiary],
      [scheme.tertiary, scheme.secondary],
      [scheme.secondary, scheme.primary],
    ];
    final palette = palettes[index % palettes.length];
    final cardWidth = height * 0.72;
    final sideHeight = height * 0.76;
    final sideWidth = sideHeight * 0.7;
    final offset = cardWidth * 0.46;

    return SizedBox(
      height: height,
      width: cardWidth + offset * 2,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Transform.translate(
            offset: Offset(-offset, 6),
            child: Transform.rotate(
              angle: -0.2,
              child: _PhotoCard(
                width: sideWidth,
                height: sideHeight,
                radius: 22,
                image: page.sidePhotos.first,
                fallbackIcon: Icons.graphic_eq_rounded,
                colors: [scheme.secondaryContainer, scheme.tertiaryContainer],
                iconColor: scheme.onSecondaryContainer.withValues(alpha: 0.6),
                iconSize: sideHeight * 0.17,
              ),
            ),
          ),
          Transform.translate(
            offset: Offset(offset, 0),
            child: Transform.rotate(
              angle: 0.2,
              child: _PhotoCard(
                width: sideWidth,
                height: sideHeight,
                radius: 22,
                image: page.sidePhotos.last,
                fallbackIcon: page.fallbackIcon,
                colors: [scheme.tertiaryContainer, scheme.secondaryContainer],
                iconColor: scheme.onTertiaryContainer.withValues(alpha: 0.55),
                iconSize: sideHeight * 0.17,
              ),
            ),
          ),
          _PhotoCard(
            width: cardWidth,
            height: height,
            radius: 26,
            elevated: true,
            image: page.photo,
            fallbackIcon: page.fallbackIcon,
            colors: palette,
            iconColor: Colors.white.withValues(alpha: 0.95),
            iconSize: height * 0.27,
            child: Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(0, 40, 0, 14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.58),
                    ],
                  ),
                ),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: const BorderRadius.all(Radius.circular(10)),
                    ),
                    child: const Text(
                      'FR  ↔  EN',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Carte photo arrondie avec ombre portée, recadrage `cover` et repli
/// dégradé + icône si l'image ne charge pas.
class _PhotoCard extends StatelessWidget {
  const _PhotoCard({
    required this.width,
    required this.height,
    required this.radius,
    required this.image,
    required this.fallbackIcon,
    required this.colors,
    required this.iconColor,
    required this.iconSize,
    this.elevated = false,
    this.child,
  });

  final double width;
  final double height;
  final double radius;
  final String image;
  final IconData fallbackIcon;
  final List<Color> colors;
  final Color iconColor;
  final double iconSize;
  final bool elevated;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final borderRadius = BorderRadius.all(Radius.circular(radius));
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: elevated ? 0.26 : 0.14),
            blurRadius: elevated ? 24 : 12,
            offset: Offset(0, elevated ? 14 : 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Repli visible uniquement si la photo ne se charge pas.
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: colors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              alignment: Alignment.center,
              child: Icon(fallbackIcon, size: iconSize, color: iconColor),
            ),
            Image.asset(
              image,
              fit: BoxFit.cover,
              width: width,
              height: height,
              errorBuilder: (context, error, stackTrace) =>
                  const SizedBox.shrink(),
            ),
            ?child,
          ],
        ),
      ),
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List<Widget>.generate(count, (position) {
        final active = position == index;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: active ? 26 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: active
                ? scheme.primary
                : scheme.onSurfaceVariant.withValues(alpha: 0.3),
            borderRadius: const BorderRadius.all(Radius.circular(4)),
          ),
        );
      }),
    );
  }
}

class _OnboardingPage {
  const _OnboardingPage({
    required this.title,
    required this.subtitle,
    required this.photo,
    required this.sidePhotos,
    required this.fallbackIcon,
  });

  final String title;
  final String subtitle;

  /// Photo principale (carte centrale).
  final String photo;

  /// Photos des deux cartes latérales (gauche puis droite).
  final List<String> sidePhotos;

  /// Icône de repli si la photo principale n'est pas disponible.
  final IconData fallbackIcon;
}
