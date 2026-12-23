import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/theme/app_theme.dart';
import 'package:easy_chat/theme/easy_chat_chrome.dart';

/// Présentation des 3 fonctions principales d'EasyChat (maquettes HTML clair & sombre).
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
    final isDark = context.isDarkMode;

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

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: context.ecOnboardingBg,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Column(
                  children: <Widget>[
                    Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(
                        height: 44,
                        child: TextButton(
                          onPressed: _finish,
                          style: TextButton.styleFrom(
                            foregroundColor: context.ecMuted,
                            textStyle: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: Text(strings.skip),
                        ),
                      ),
                    ),
                    Expanded(
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: pages.length,
                        onPageChanged: (value) => setState(() => _page = value),
                        itemBuilder: (context, index) {
                          final page = pages[index];
                          return Column(
                            children: <Widget>[
                              Expanded(
                                child: Center(child: _PageVisual(index: index)),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                page.title,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                  color: context.ecText,
                                  letterSpacing: -0.5,
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                page.subtitle,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 17,
                                  color: context.ecMuted,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 22),
                            ],
                          );
                        },
                      ),
                    ),
                    _PageDots(count: pages.length, index: _page),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: Material(
                        color: context.ecPrimary,
                        shape: const StadiumBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: _next,
                          child: Center(
                            child: Text(
                              _isLast ? strings.getStarted : strings.next,
                              style: TextStyle(
                                color: context.ecOnPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PageVisual extends StatelessWidget {
  const _PageVisual({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final child = switch (index) {
      0 => const _ChatIllustration(),
      1 => const _VoiceIllustration(),
      _ => const _CallIllustration(),
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final targetMinHeight = constraints.maxHeight >= 320 ? 320.0 : 0.0;
        final card = Container(
          width: double.infinity,
          constraints: BoxConstraints(
            maxWidth: 390,
            minHeight: targetMinHeight,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          decoration: BoxDecoration(
            color: context.ecOnboardingCard,
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: context.ecBorder, width: 1),
          ),
          child: child,
        );

        return FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: constraints.maxWidth.clamp(0.0, 390.0),
            child: card,
          ),
        );
      },
    );
  }
}

class _ChatIllustration extends StatelessWidget {
  const _ChatIllustration();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Align(
          alignment: Alignment.centerRight,
          child: _Bubble(text: 'Salut ! Ça va ?', outgoing: true),
        ),
        const SizedBox(height: 14),
        const Align(
          alignment: Alignment.centerLeft,
          child: _Bubble(text: 'Hi! How are you?', outgoing: false),
        ),
        const SizedBox(height: 14),
        const Align(
          alignment: Alignment.centerRight,
          child: _Bubble(text: '¡Hola! ¿Qué tal?', outgoing: true),
        ),
      ],
    );
  }
}

class _VoiceIllustration extends StatelessWidget {
  const _VoiceIllustration();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 240),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: context.ecOnboardingBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: context.ecBorder, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  width: 130,
                  child: EasyChatWaveform(
                    color: context.ecText,
                    height: 28,
                    bars: const [
                      0.42,
                      0.78,
                      0.50,
                      0.92,
                      0.64,
                      0.28,
                      0.82,
                      0.56,
                      0.96,
                      0.62,
                      0.42,
                      0.72,
                      0.28,
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '0:07',
                  style: TextStyle(color: context.ecText, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Align(
          alignment: Alignment.centerRight,
          child: _Bubble(
            text: "« J'arrive dans cinq minutes. »",
            outgoing: true,
          ),
        ),
      ],
    );
  }
}

class _CallIllustration extends StatelessWidget {
  const _CallIllustration();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const _LanguageBadge(label: 'AW'),
              Text(
                '···',
                style: TextStyle(
                  color: context.ecText,
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3,
                ),
              ),
              const _LanguageBadge(label: 'KO'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Align(
          alignment: Alignment.centerLeft,
          child: _Bubble(text: 'I miss you all.', outgoing: false),
        ),
        const SizedBox(height: 14),
        const Align(
          alignment: Alignment.centerRight,
          child: _Bubble(text: 'Vous me manquez tous.', outgoing: true),
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.outgoing});

  final String text;
  final bool outgoing;

  @override
  Widget build(BuildContext context) {
    final bg = outgoing ? context.ecPrimary : context.ecOnboardingBg;
    final fg = outgoing ? context.ecOnPrimary : context.ecText;

    return Container(
      constraints: const BoxConstraints(maxWidth: 240),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.ecBorder, width: 1),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 17,
          fontWeight: FontWeight.w400,
          height: 1.3,
        ),
      ),
    );
  }
}

class _LanguageBadge extends StatelessWidget {
  const _LanguageBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 88,
      height: 88,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.ecOnboardingBg,
        shape: BoxShape.circle,
        border: Border.all(color: context.ecPrimary, width: 2),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: context.ecText,
          fontWeight: FontWeight.w700,
          fontSize: 24,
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
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List<Widget>.generate(count, (position) {
        final active = position == index;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: active ? 24 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: active ? context.ecPrimary : context.ecDotInactive,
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
