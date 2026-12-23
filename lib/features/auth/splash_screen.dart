import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/onboarding_screen.dart';
import 'package:easy_chat/features/auth/widgets/auth_images.dart';

/// Écran d'ouverture : photo plein écran d'amis réunis au coucher du soleil
/// (`AuthImages.splash`), voile plat léger (clair) ou plus soutenu (sombre),
/// puis redirection vers l'onboarding (ou le fil si une session Firebase est active).
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.delay = const Duration(milliseconds: 3500),
    this.isAuthenticated,
    this.onFinished,
  });

  /// Durée d'affichage avant redirection.
  final Duration delay;

  /// Force l'état de connexion (utile en test) ; `null` = session Firebase.
  final bool? isAuthenticated;

  /// Callback informatif, appelé juste avant la navigation.
  final VoidCallback? onFinished;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, _goNext);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _goNext() {
    if (!mounted) {
      return;
    }
    widget.onFinished?.call();
    final navigator = Navigator.of(context);
    final loggedIn = widget.isAuthenticated ?? _hasSession();
    if (loggedIn) {
      navigator.pushReplacementNamed(AppRoutes.feed);
    } else {
      navigator.pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const OnboardingScreen()),
      );
    }
  }

  static bool _hasSession() {
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final overlayColor =
        Colors.black.withValues(alpha: isDark ? 0.45 : 0.08);
    const titleShadow = [
      Shadow(
        color: Color(0xB3000000),
        blurRadius: 12,
        offset: Offset(0, 2),
      ),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF1B1712),
        body: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              AuthImages.splash,
              cacheWidth: 1080,
              cacheHeight: 1920,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              semanticLabel: 'Amis réunis au coucher du soleil',
              errorBuilder: (context, error, stackTrace) =>
                  const ColoredBox(color: Color(0xFF1B1712)),
            ),
            ColoredBox(color: overlayColor),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final topOffset = (constraints.maxHeight * 0.20)
                      .clamp(80.0, 170.0);
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      children: [
                        SizedBox(height: topOffset),
                        const Text(
                          'EasyChat',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 46,
                            fontWeight: FontWeight.w800,
                            fontStyle: FontStyle.italic,
                            letterSpacing: -0.8,
                            color: Colors.white,
                            shadows: titleShadow,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Des langues différentes, toujours proches.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            height: 1.35,
                            shadows: titleShadow,
                          ),
                        ),
                        const Spacer(),
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ),
                        const SizedBox(height: 32),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
