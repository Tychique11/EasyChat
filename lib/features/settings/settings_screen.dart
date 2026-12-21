import 'package:flutter/material.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/auth_service.dart';
import 'package:easy_chat/features/profile/language_controller.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/features/profile/segmented_choice.dart';
import 'package:easy_chat/features/settings/theme_controller.dart';

/// Réglages : thème (système / clair / sombre), langue, mode de discussion,
/// accès au profil et déconnexion.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    this.themeController,
    this.languageController,
    this.authService,
  });

  /// Contrôleurs injectables ; `null` = provider puis contrôleur local.
  final ThemeController? themeController;
  final LanguageController? languageController;
  final AuthService? authService;

  @override
  Widget build(BuildContext context) {
    return _SettingsBody(
      themeController: themeController,
      languageController: languageController,
      authService: authService,
    );
  }
}

class _SettingsBody extends StatefulWidget {
  const _SettingsBody({
    this.themeController,
    this.languageController,
    this.authService,
  });

  final ThemeController? themeController;
  final LanguageController? languageController;
  final AuthService? authService;

  @override
  State<_SettingsBody> createState() => _SettingsBodyState();
}

class _SettingsBodyState extends State<_SettingsBody> {
  ThemeController? _theme;
  LanguageController? _language;
  bool _ownsTheme = false;
  bool _ownsLanguage = false;
  bool _initialized = false;
  bool _signingOut = false;
  late Listenable _merged;
  late final AuthService _auth = widget.authService ?? AuthService();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;

    final providedTheme = maybeRead<ThemeController>(context);
    _theme = widget.themeController ?? providedTheme ?? ThemeController();
    _ownsTheme = widget.themeController == null && providedTheme == null;

    final providedLanguage = maybeRead<LanguageController>(context);
    _language =
        widget.languageController ?? providedLanguage ?? LanguageController();
    _ownsLanguage =
        widget.languageController == null && providedLanguage == null;

    _merged = Listenable.merge([_theme, _language]);

    final language = _language!;
    if (language.user == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) {
          return;
        }
        final live = await _auth.currentProfile();
        if (!mounted) {
          return;
        }
        await language.load(live ?? SampleData.me);
      });
    }
  }

  @override
  void dispose() {
    if (_ownsTheme) {
      _theme?.dispose();
    }
    if (_ownsLanguage) {
      _language?.dispose();
    }
    super.dispose();
  }

  Future<void> _signOut() async {
    setState(() => _signingOut = true);
    await _auth.signOut();
    if (!mounted) {
      return;
    }
    setState(() => _signingOut = false);
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final themeController = _theme;
    final languageController = _language;

    if (themeController == null || languageController == null) {
      return const Scaffold(body: SizedBox.shrink());
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListenableBuilder(
              listenable: _merged,
              builder: (context, _) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    _SettingsSection(
                      icon: Icons.palette_outlined,
                      title: 'Apparence',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Thème de l’application',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 10),
                          SegmentedChoice<ThemeMode>(
                            selected: themeController.mode,
                            onChanged: themeController.setMode,
                            options: const [
                              ChoiceOption(
                                value: ThemeMode.system,
                                label: 'Système',
                                icon: Icons.brightness_auto_rounded,
                              ),
                              ChoiceOption(
                                value: ThemeMode.light,
                                label: 'Clair',
                                icon: Icons.light_mode_outlined,
                              ),
                              ChoiceOption(
                                value: ThemeMode.dark,
                                label: 'Sombre',
                                icon: Icons.dark_mode_outlined,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _SettingsSection(
                      icon: Icons.translate_rounded,
                      title: 'Langue',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ta langue native, utilisée pour la traduction et '
                            'les appels.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 10),
                          SegmentedChoice<AppLanguage>(
                            selected: languageController.language,
                            onChanged: languageController.setLanguage,
                            options: const [
                              ChoiceOption(
                                value: AppLanguage.fr,
                                label: 'Français',
                                code: 'FR',
                              ),
                              ChoiceOption(
                                value: AppLanguage.en,
                                label: 'English',
                                code: 'EN',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _SettingsSection(
                      icon: Icons.forum_outlined,
                      title: 'Mode par défaut',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Dans une conversation, tu peux passer du texte '
                            'au vocal à tout moment, comme sur WhatsApp, et '
                            'choisir la langue que tu parles.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 10),
                          SegmentedChoice<InteractionMode>(
                            selected: languageController.mode,
                            onChanged: languageController.setMode,
                            options: const [
                              ChoiceOption(
                                value: InteractionMode.text,
                                label: 'Texte',
                                icon: Icons.keyboard_alt_outlined,
                              ),
                              ChoiceOption(
                                value: InteractionMode.voice,
                                label: 'Vocal',
                                icon: Icons.mic_none_rounded,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.person_outline_rounded),
                              title: const Text('Profil'),
                              subtitle: const Text(
                                'Nom, initiales et langue native',
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(12),
                                ),
                              ),
                              onTap: () => Navigator.of(
                                context,
                              ).pushNamed(AppRoutes.profile),
                            ),
                            const Divider(height: 1),
                            ListTile(
                              enabled: !_signingOut,
                              leading: Icon(
                                Icons.logout_rounded,
                                color: scheme.error,
                              ),
                              title: Text(
                                _signingOut ? 'Déconnexion…' : 'Se déconnecter',
                                style: TextStyle(
                                  color: scheme.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(12),
                                ),
                              ),
                              onTap: _signOut,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Center(
                      child: Text(
                        'EasyChat · Français ↔ English',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: scheme.primary),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}
