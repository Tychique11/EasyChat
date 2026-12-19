import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/onboarding_screen.dart';

/// Écran d'ouverture : marque EasyChat sur dégradé, puis redirection vers
/// l'onboarding (ou le fil si une session Firebase est déjà active).
///
/// Les photos de la maquette nécessiteraient des assets déclarés dans
/// `pubspec.yaml` (réservé au Membre 1) : le rendu utilise donc un dégradé
/// dérivé du thème, sans dépendance externe.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.delay = const Duration(milliseconds: 1600),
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
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [top, bottom],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),
              Text(
                'EasyChat',
                style: TextStyle(
                  fontSize: 46,
                  fontWeight: FontWeight.w600,
                  fontStyle: FontStyle.italic,
                  letterSpacing: -1.2,
                  color: Colors.white.withValues(alpha: 0.96),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  'PARLE LIBREMENT · CONNECTE LE MONDE',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 2.6,
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
              ),
              const Spacer(flex: 4),
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 36),
            ],
          ),
        ),
      ),
    );
  }
}
