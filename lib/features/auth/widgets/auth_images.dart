/// Chemins des photos du module d'authentification (Membre 2).
///
/// Les fichiers sont stockés dans `lib/features/auth/assets/images/`, déclaré
/// dans la section `assets:` de `pubspec.yaml`.
abstract final class AuthImages {
  static const String _base = 'lib/features/auth/assets/images';

  /// Splash : amis réunis au coucher du soleil (portrait 1080×1920).
  static const String splash = '$_base/splash.jpg';

  /// Onboarding 1 : homme souriant au téléphone (portrait 800×1080).
  static const String onboardingCall = '$_base/onboarding_call.jpg';

  /// Onboarding : femme au café sur son smartphone (portrait 800×1080).
  static const String onboardingCafe = '$_base/onboarding_cafe.jpg';

  /// Onboarding : homme en appel à son bureau (portrait 800×1080).
  static const String onboardingLaugh = '$_base/onboarding_laugh.jpg';

  /// Onboarding : femme souriante en appel vidéo (portrait 800×1080).
  static const String onboardingVideo = '$_base/onboarding_video.jpg';

  /// Onboarding : femme en conversation téléphonique au café (portrait 800×1080).
  static const String onboardingChat = '$_base/onboarding_chat.jpg';
}
