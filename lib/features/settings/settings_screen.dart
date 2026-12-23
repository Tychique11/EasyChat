import 'package:flutter/material.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/auth_service.dart';
import 'package:easy_chat/features/profile/initials.dart';
import 'package:easy_chat/features/profile/language_controller.dart';
import 'package:easy_chat/features/profile/language_picker.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/features/settings/theme_controller.dart';
import 'package:easy_chat/models/app_user.dart';

/// Onglet Paramètres (style Messenger) : photo profil, infos perso, langue.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    this.themeController,
    this.languageController,
    this.authService,
  });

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
    if (_initialized) return;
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
        if (!mounted) return;
        final live = await _auth.currentProfile();
        if (!mounted) return;
        await language.load(live ?? SampleData.me);
      });
    }
  }

  @override
  void dispose() {
    if (_ownsTheme) _theme?.dispose();
    if (_ownsLanguage) _language?.dispose();
    super.dispose();
  }

  Future<void> _signOut() async {
    setState(() => _signingOut = true);
    await _auth.signOut();
    if (!mounted) return;
    setState(() => _signingOut = false);
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  void _openPersonalInfo(AppUser user, LanguageController language) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            _PersonalInfoPage(user: user, languageController: language),
      ),
    );
  }

  void _openLanguage(LanguageController language) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _LanguagePage(languageController: language),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final themeController = _theme;
    final languageController = _language;
    if (themeController == null || languageController == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _merged,
          builder: (context, _) {
            final user = languageController.user ?? SampleData.me;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Text(
                  strings.settings,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 44,
                        backgroundColor: scheme.primaryContainer,
                        backgroundImage:
                            (user.photoUrl != null && user.photoUrl!.isNotEmpty)
                            ? ResizeImage(
                                NetworkImage(user.photoUrl!),
                                width: 160,
                                height: 160,
                                policy: ResizeImagePolicy.fit,
                              )
                            : null,
                        child: (user.photoUrl == null || user.photoUrl!.isEmpty)
                            ? Text(
                                initialsFor(user.name),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: scheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            : null,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: InkWell(
                          onTap: () => _showPhotoSheet(context),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.camera_alt_rounded,
                              size: 16,
                              color: scheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    user.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Center(
                  child: Text(
                    user.email,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _tile(
                  context,
                  icon: Icons.person_outline_rounded,
                  title: strings.personalInfo,
                  subtitle: strings.personalInfoSubtitle,
                  onTap: () => _openPersonalInfo(user, languageController),
                ),
                _tile(
                  context,
                  icon: Icons.language_rounded,
                  title: strings.languageLabel,
                  subtitle: languageController.language.displayName,
                  onTap: () => _openLanguage(languageController),
                ),
                _tile(
                  context,
                  icon: Icons.palette_outlined,
                  title: strings.theme,
                  subtitle: switch (themeController.mode) {
                    ThemeMode.system => strings.system,
                    ThemeMode.light => strings.light,
                    ThemeMode.dark => strings.dark,
                  },
                  onTap: () => _showThemeSheet(context, themeController),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _signingOut ? null : _signOut,
                  icon: _signingOut
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.logout_rounded, size: 18),
                  label: Text(strings.signOut),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.4)),
        ),
        child: ListTile(
          dense: true,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          leading: Icon(icon, size: 22, color: scheme.primary),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
        ),
      ),
    );
  }

  void _showPhotoSheet(BuildContext context) {
    final strings = AppStrings.of(context);
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                strings.changePhoto,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              Text(strings.photoSoonLong, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(strings.close),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showThemeSheet(BuildContext context, ThemeController controller) {
    final strings = AppStrings.of(context);
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            for (final m in [ThemeMode.system, ThemeMode.light, ThemeMode.dark])
              ListTile(
                leading: Icon(
                  m == ThemeMode.system
                      ? Icons.brightness_auto_rounded
                      : m == ThemeMode.light
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                ),
                title: Text(switch (m) {
                  ThemeMode.system => strings.system,
                  ThemeMode.light => strings.light,
                  ThemeMode.dark => strings.dark,
                }),
                trailing: controller.mode == m
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () {
                  controller.setMode(m);
                  Navigator.pop(ctx);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _PersonalInfoPage extends StatelessWidget {
  const _PersonalInfoPage({
    required this.user,
    required this.languageController,
  });
  final AppUser user;
  final LanguageController languageController;

  String _genderLabel(String? g) => switch (g) {
    'male' => 'Homme',
    'female' => 'Femme',
    'other' => 'Autre',
    _ => 'Non renseigné',
  };

  @override
  Widget build(BuildContext context) {
    String fmtDate(DateTime? d) => d == null
        ? 'Non renseigné'
        : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    return Scaffold(
      appBar: AppBar(title: const Text('Informations personnelles')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(title: const Text('Nom'), subtitle: Text(user.name)),
          ListTile(title: const Text('Email'), subtitle: Text(user.email)),
          ListTile(
            title: const Text('Sexe'),
            subtitle: Text(_genderLabel(user.gender)),
          ),
          ListTile(
            title: const Text('Date de naissance'),
            subtitle: Text(fmtDate(user.birthDate)),
          ),
          const SizedBox(height: 12),
          Text(
            'La modification complète du profil sera disponible prochainement.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _LanguagePage extends StatelessWidget {
  const _LanguagePage({required this.languageController});
  final LanguageController languageController;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Langue')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Choisis ta langue. Elle sera utilisée pour la traduction et les appels.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            ListenableBuilder(
              listenable: languageController,
              builder: (context, _) => LanguagePicker(
                value: languageController.language,
                onChanged: languageController.setLanguage,
                label: 'Langue',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
