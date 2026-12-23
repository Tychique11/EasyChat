import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/onboarding_screen.dart';
import 'package:easy_chat/features/auth/widgets/auth_images.dart';

/// Écran d'ouverture : photo plein écran d'amis réunis au coucher du soleil
/// (`AuthImages.splash`), marque EasyChat par-dessus, puis redirection vers
/// l'onboarding (ou le fil si une session Firebase est déjà active).
///
/// Un dégradé de thème sert de repli derrière la photo : si l'asset n'est pas
/// disponible, l'écran reste lisible.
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
      // Firebase indisponible : on démarre sur l'onboarding.
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final top = Color.lerp(scheme.primary, Colors.black, 0.18)!;
    final bottom = Color.lerp(scheme.primary, Colors.black, 0.68)!;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Repli : dégradé de thème si la photo ne charge pas.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [top, bottom],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          Image.asset(
            AuthImages.splash,
            cacheWidth: 1080,
            cacheHeight: 1920,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            semanticLabel: 'Amis réunis au coucher du soleil',
            errorBuilder: (context, error, stackTrace) =>
                const SizedBox.shrink(),
          ),
          // Voile sombre en haut (lisibilité du titre) et en bas (progression).
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.52),
                  Colors.black.withValues(alpha: 0.24),
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.12),
                  Colors.black.withValues(alpha: 0.66),
                ],
                stops: const [0.0, 0.28, 0.5, 0.72, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 2),
                Text(
                  'EasyChat',
                  style: TextStyle(
                    fontSize: 46,
                    fontWeight: FontWeight.w600,
                    fontStyle: FontStyle.italic,
                    letterSpacing: -1.2,
                    color: Colors.white.withValues(alpha: 0.97),
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 18,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    'Des langues différentes, toujours proches.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.2,
                      color: Colors.white.withValues(alpha: 0.86),
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.4),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(flex: 7),
                SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 36),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
