import 'package:flutter/material.dart';

import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/routes.dart';

/// Présentation des 3 fonctions principales d'EasyChat.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _page = 0;

  bool get _isLast => _page == 2;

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
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;

    final pages = <_OnboardingPage>[
      _OnboardingPage(
        title: strings.onboard1Title,
        subtitle: strings.onboard1Subtitle,
      ),
      _OnboardingPage(
        title: strings.onboard2Title,
        subtitle: strings.onboard2Subtitle,
      ),
      _OnboardingPage(
        title: strings.onboard3Title,
        subtitle: strings.onboard3Subtitle,
      ),
    ];

    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                  child: Row(
                    children: <Widget>[
                      const Spacer(),
                      TextButton(
                        onPressed: _finish,
                        child: Text(
                          strings.skip,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: pages.length,
                    onPageChanged: (value) => setState(() => _page = value),
                    itemBuilder: (context, index) {
                      final page = pages[index];
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final height = (constraints.maxHeight * 0.68)
                                      .clamp(220.0, 390.0);
                                  return Center(
                                    child: _PageVisual(
                                      index: index,
                                      height: height,
                                      dark: dark,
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
                                fontWeight: FontWeight.w800,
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
                _PageDots(count: pages.length, index: _page),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                  child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton(
                      onPressed: _next,
                      style: FilledButton.styleFrom(
                        backgroundColor: dark
                            ? const Color(0xFFF5F6F7)
                            : const Color(0xFF2451D6),
                        foregroundColor: dark
                            ? const Color(0xFF111827)
                            : const Color(0xFFFFFFFF),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(Radius.circular(16)),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Text(_isLast ? strings.getStarted : strings.next),
                    ),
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

class _PageVisual extends StatelessWidget {
  const _PageVisual({
    required this.index,
    required this.height,
    required this.dark,
  });

  final int index;
  final double height;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final primary = dark ? const Color(0xFFF5F6F7) : const Color(0xFF2451D6);
    final card = dark ? const Color(0xFF1F2228) : const Color(0xFFFFFFFF);
    final border = dark ? const Color(0xFF343840) : const Color(0xFFE2E6EF);

    final illustration = switch (index) {
      0 => _ChatIllustration(primary: primary, card: card, border: border),
      1 => _VoiceIllustration(primary: primary, card: card, border: border),
      _ => _CallIllustration(primary: primary, card: card, border: border),
    };

    return SizedBox(
      height: height,
      width: double.infinity,
      child: illustration,
    );
  }
}

class _ChatIllustration extends StatelessWidget {
  const _ChatIllustration({
    required this.primary,
    required this.card,
    required this.border,
  });

  final Color primary;
  final Color card;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return _IllustrationCard(
      card: card,
      border: border,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Align(
            alignment: Alignment.centerRight,
            child: _Bubble(
              text: 'Salut ! Ça va ?',
              color: primary,
              foreground: card,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: _Bubble(
              text: 'Hi! How are you?',
              color: card,
              foreground: primary,
              border: border,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: _Bubble(
              text: '¡Hola! ¿Qué tal?',
              color: primary,
              foreground: card,
            ),
          ),
        ],
      ),
    );
  }
}

class _VoiceIllustration extends StatelessWidget {
  const _VoiceIllustration({
    required this.primary,
    required this.card,
    required this.border,
  });

  final Color primary;
  final Color card;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return _IllustrationCard(
      card: card,
      border: border,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.graphic_eq_rounded, color: primary, size: 26),
                const SizedBox(width: 8),
                const Expanded(child: _Waveform()),
                const SizedBox(width: 8),
                Text('0:07', style: TextStyle(color: primary, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: _Bubble(
              text: "« J'arriver dans cinq minutes.",
              color: primary,
              foreground: card,
              maxWidth: 220,
            ),
          ),
        ],
      ),
    );
  }
}

class _CallIllustration extends StatelessWidget {
  const _CallIllustration({
    required this.primary,
    required this.card,
    required this.border,
  });

  final Color primary;
  final Color card;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return _IllustrationCard(
      card: card,
      border: border,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              _LanguageBadge(label: 'AW', primary: primary, border: border),
              const SizedBox(width: 16),
              Text('•••', style: TextStyle(color: primary)),
              const SizedBox(width: 16),
              _LanguageBadge(label: 'KO', primary: primary, border: border),
            ],
          ),
          const SizedBox(height: 8),
          _Bubble(
            text: 'I miss you all.',
            color: card,
            foreground: primary,
            border: border,
            maxWidth: 220,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: _Bubble(
              text: 'Vous me manquez tous.',
              color: card,
              foreground: primary,
              border: border,
              maxWidth: 230,
            ),
          ),
        ],
      ),
    );
  }
}

class _IllustrationCard extends StatelessWidget {
  const _IllustrationCard({
    required this.card,
    required this.border,
    required this.child,
  });

  final Color card;
  final Color border;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 390),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: border),
      ),
      child: child,
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.text,
    required this.color,
    required this.foreground,
    this.border,
    this.maxWidth = 180,
  });

  final String text;
  final Color color;
  final Color foreground;
  final Color? border;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
        border: border == null ? null : Border.all(color: border!),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _LanguageBadge extends StatelessWidget {
  const _LanguageBadge({
    required this.label,
    required this.primary,
    required this.border,
  });

  final String label;
  final Color primary;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      height: 76,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: primary, width: 2),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: primary,
          fontWeight: FontWeight.w800,
          fontSize: 18,
        ),
      ),
    );
  }
}

class _Waveform extends StatelessWidget {
  const _Waveform();

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final heights = <double>[18, 24, 14, 30, 16, 22, 28, 12, 24, 18, 26, 16];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: heights
          .map(
            (height) => Container(
              width: 3,
              height: height,
              decoration: BoxDecoration(
                color: primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          )
          .toList(growable: false),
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
  const _OnboardingPage({required this.title, required this.subtitle});

  final String title;
  final String subtitle;
}
