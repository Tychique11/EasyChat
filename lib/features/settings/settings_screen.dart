import 'package:flutter/material.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/auth_service.dart';
import 'package:easy_chat/features/profile/initials.dart';
import 'package:easy_chat/features/profile/language_controller.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/features/settings/theme_controller.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/theme/app_theme.dart';
import 'package:easy_chat/theme/easy_chat_chrome.dart';

/// Onglet Paramètres fidèle aux maquettes HTML Paramètres (clair & sombre).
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
    final themeController = _theme;
    final languageController = _language;
    if (themeController == null || languageController == null) {
      return const Scaffold(body: SizedBox.shrink());
    }

    return EasyChatHeaderSheet(
      header: Align(
        alignment: Alignment.centerLeft,
        child: EasyChatHeaderTitle(title: strings.settings),
      ),
      child: ListenableBuilder(
        listenable: _merged,
        builder: (context, _) {
          final user = languageController.user ?? SampleData.me;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            children: [
              Center(
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: () => _showPhotoSheet(context),
                      child: EasyChatAvatar(
                        label: initialsFor(user.name),
                        size: 96,
                        fontSize: 28,
                        photoUrl: user.photoUrl,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      user.name,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: context.ecText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: context.ecMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _tile(
                context,
                icon: Icons.person_outline_rounded,
                title: strings.personalInfo,
                subtitle: strings.personalInfoSubtitle,
                onTap: () => _openPersonalInfo(user, languageController),
              ),
              const SizedBox(height: 12),
              _tile(
                context,
                icon: Icons.language_rounded,
                title: strings.languageLabel,
                subtitle: languageController.language.displayName,
                onTap: () => _openLanguage(languageController),
              ),
              const SizedBox(height: 12),
              _tile(
                context,
                icon: Icons.wb_sunny_outlined,
                title: strings.theme,
                subtitle: switch (themeController.mode) {
                  ThemeMode.system => strings.system,
                  ThemeMode.light => strings.light,
                  ThemeMode.dark => strings.dark,
                },
                onTap: () => _showThemeSheet(context, themeController),
              ),
              const SizedBox(height: 12),
              EasyChatPillButton(
                label: strings.signOut,
                primary: false,
                loading: _signingOut,
                onPressed: _signingOut ? null : _signOut,
              ),
            ],
          );
        },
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
    return EasyChatCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 24, color: context.ecText),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: context.ecText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    color: context.ecMuted,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '›',
            style: TextStyle(
              fontSize: 22,
              color: context.ecMuted,
              height: 1,
            ),
          ),
        ],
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
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: ctx.ecText,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                strings.photoSoonLong,
                textAlign: TextAlign.center,
                style: TextStyle(color: ctx.ecMuted),
              ),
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
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final m in [
                ThemeMode.system,
                ThemeMode.light,
                ThemeMode.dark,
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: EasyChatCard(
                    onTap: () {
                      controller.setMode(m);
                      Navigator.pop(ctx);
                    },
                    borderRadius: 16,
                    borderColor:
                        controller.mode == m ? ctx.ecPrimary : ctx.ecBorder,
                    borderWidth: controller.mode == m ? 2 : 1,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SizedBox(
                      height: 52,
                      child: Row(
                        children: [
                          Icon(
                            m == ThemeMode.system
                                ? Icons.brightness_auto_rounded
                                : m == ThemeMode.light
                                ? Icons.light_mode_outlined
                                : Icons.dark_mode_outlined,
                            color: ctx.ecText,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              switch (m) {
                                ThemeMode.system => strings.system,
                                ThemeMode.light => strings.light,
                                ThemeMode.dark => strings.dark,
                              },
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: ctx.ecText,
                              ),
                            ),
                          ),
                          if (controller.mode == m)
                            Icon(
                              Icons.check_rounded,
                              color: ctx.ecText,
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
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

    Widget infoCard(String label, String value) => EasyChatCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 13, color: context.ecMuted),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.ecText,
                  ),
                ),
              ],
            ),
          ),
        );

    return EasyChatHeaderSheet(
      header: Align(
        alignment: Alignment.centerLeft,
        child: EasyChatHeaderTitle(
          title: 'Informations personnelles',
          showBack: true,
          onBack: () => Navigator.of(context).maybePop(),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        children: [
          infoCard('Nom', user.name),
          const SizedBox(height: 12),
          infoCard('Email', user.email),
          const SizedBox(height: 12),
          infoCard('Sexe', _genderLabel(user.gender)),
          const SizedBox(height: 12),
          infoCard('Date de naissance', fmtDate(user.birthDate)),
          const SizedBox(height: 16),
          Text(
            'La modification complète du profil sera disponible prochainement.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: context.ecMuted),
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
    return EasyChatHeaderSheet(
      header: Align(
        alignment: Alignment.centerLeft,
        child: EasyChatHeaderTitle(
          title: 'Langue',
          subtitle: 'Pour la traduction et les appels',
          showBack: true,
          onBack: () => Navigator.of(context).maybePop(),
        ),
      ),
      child: ListenableBuilder(
        listenable: languageController,
        builder: (context, _) {
          final current = languageController.language;
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
            itemCount: AppLanguage.values.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final lang = AppLanguage.values[index];
              final selected = lang == current;
              return EasyChatCard(
                onTap: () => languageController.setLanguage(lang),
                borderRadius: 16,
                borderColor:
                    selected ? context.ecPrimary : context.ecBorder,
                borderWidth: selected ? 2 : 1,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: SizedBox(
                  height: 48,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        lang.displayName,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: context.ecText,
                        ),
                      ),
                      if (selected)
                        Icon(
                          Icons.check_rounded,
                          color: context.ecText,
                          size: 20,
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
