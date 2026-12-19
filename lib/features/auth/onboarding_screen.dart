import 'package:flutter/material.dart';

import 'package:easy_chat/core/routes.dart';

/// Onboarding en 3 pages, façon maquette : titre fort, visuel, indicateur de
/// pages et bouton plein en bas. « Passer » mène directement à la connexion.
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
      icon: Icons.translate_rounded,
      secondaryIcon: Icons.record_voice_over_rounded,
    ),
    _OnboardingPage(
      title: 'Des messages traduits',
      subtitle:
          'Écris en français, ton correspondant lit en anglais. Et inversement.',
      icon: Icons.forum_rounded,
      secondaryIcon: Icons.auto_awesome_rounded,
    ),
    _OnboardingPage(
      title: 'Des appels vraiment traduits',
      subtitle:
          'Ta voix devient du texte, traduit puis lu à voix haute. Sans barrière.',
      icon: Icons.call_rounded,
      secondaryIcon: Icons.graphic_eq_rounded,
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
                              style: theme.textTheme.headlineMedium,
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

/// Visuel du carrousel : deux cartes inclinées derrière une carte centrale.
/// Remplace les photos de la maquette par un dégradé thème + icônes.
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
              child: _SideCard(
                width: sideWidth,
                height: sideHeight,
                icon: page.secondaryIcon,
                colors: [scheme.secondaryContainer, scheme.tertiaryContainer],
                iconColor: scheme.onSecondaryContainer.withValues(alpha: 0.6),
              ),
            ),
          ),
          Transform.translate(
            offset: Offset(offset, 0),
            child: Transform.rotate(
              angle: 0.2,
              child: _SideCard(
                width: sideWidth,
                height: sideHeight,
                icon: page.secondaryIcon,
                colors: [scheme.tertiaryContainer, scheme.secondaryContainer],
                iconColor: scheme.onTertiaryContainer.withValues(alpha: 0.55),
              ),
            ),
          ),
          _CenterCard(
            width: cardWidth,
            height: height,
            icon: page.icon,
            colors: palette,
          ),
        ],
      ),
    );
  }
}

class _CenterCard extends StatelessWidget {
  const _CenterCard({
    required this.width,
    required this.height,
    required this.icon,
    required this.colors,
  });

  final double width;
  final double height;
  final IconData icon;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.all(Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: -height * 0.16,
            right: -width * 0.22,
            child: Container(
              width: width * 0.8,
              height: width * 0.8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
          ),
          Center(
            child: Icon(
              icon,
              size: height * 0.27,
              color: Colors.white.withValues(alpha: 0.95),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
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
        ],
      ),
    );
  }
}

class _SideCard extends StatelessWidget {
  const _SideCard({
    required this.width,
    required this.height,
    required this.icon,
    required this.colors,
    required this.iconColor,
  });

  final double width;
  final double height;
  final IconData icon;
  final List<Color> colors;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: const BorderRadius.all(Radius.circular(22)),
      ),
      child: Icon(icon, size: height * 0.17, color: iconColor),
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
    required this.icon,
    required this.secondaryIcon,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final IconData secondaryIcon;
}
