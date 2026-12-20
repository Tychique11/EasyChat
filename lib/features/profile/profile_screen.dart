import 'package:flutter/material.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/auth_service.dart';
import 'package:easy_chat/features/auth/widgets/auth_widgets.dart';
import 'package:easy_chat/features/profile/initials.dart';
import 'package:easy_chat/features/profile/language_controller.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/features/profile/segmented_choice.dart';
import 'package:easy_chat/models/app_user.dart';

/// Profil : nom, e-mail, avatar à initiales, langue et mode de discussion.
///
/// Fonctionne branché sur le `Provider<LanguageController>` du Membre 1, ou de
/// façon autonome (contrôleur local + `SampleData.me`) tant que l'auth n'est
/// pas fusionnée.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    this.user,
    this.controller,
    this.authService,
  });

  /// Profil à afficher ; `null` = utilisateur connecté, sinon `SampleData.me`.
  final AppUser? user;

  /// Contrôleur partagé ; `null` = provider puis contrôleur local.
  final LanguageController? controller;

  /// Injectable pour les tests.
  final AuthService? authService;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  LanguageController? _controller;
  bool _ownsController = false;
  bool _initialized = false;
  bool _signingOut = false;
  late final AuthService _auth = widget.authService ?? AuthService();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final provided = maybeRead<LanguageController>(context);
    _controller = widget.controller ?? provided ?? LanguageController();
    _ownsController = widget.controller == null && provided == null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadProfile());
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller?.dispose();
    }
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final controller = _controller;
    if (controller == null || !mounted) {
      return;
    }
    if (widget.user != null) {
      await controller.load(widget.user!);
      return;
    }
    final known = controller.user;
    if (known != null) {
      await controller.load(known);
      return;
    }
    final live = await _auth.currentProfile();
    if (!mounted) {
      return;
    }
    await controller.load(live ?? SampleData.me);
  }

  void _continue() {
    // « Continuer » termine la configuration du profil et donne accès à
    // l'application (fil), avec une pile de navigation propre.
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.feed, (route) => false);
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

  void _photoNotAvailable() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('L’ajout d’une photo arrive bientôt.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final controller = _controller;

    if (controller == null) {
      return const Scaffold(body: SizedBox.shrink());
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final user = controller.user ?? widget.user ?? SampleData.me;
                return Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                AuthBackButton(
                                  onPressed: () =>
                                      Navigator.of(context).maybePop(),
                                ),
                                const Spacer(),
                                IconButton(
                                  onPressed: () => Navigator.of(
                                    context,
                                  ).pushNamed(AppRoutes.settings),
                                  icon: const Icon(
                                    Icons.settings_outlined,
                                    size: 22,
                                  ),
                                  tooltip: 'Paramètres',
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Ton profil',
                              style: theme.textTheme.headlineMedium?.copyWith(
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Choisis ta langue native et ton mode de '
                              'discussion.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 24),
                            _Avatar(
                              initials: initialsFor(user.name),
                              onTap: _photoNotAvailable,
                            ),
                            const SizedBox(height: 28),
                            _InfoField(
                              icon: Icons.person_outline_rounded,
                              label: 'Nom affiché',
                              value: user.name,
                            ),
                            const SizedBox(height: 12),
                            _InfoField(
                              icon: Icons.mail_outline_rounded,
                              label: 'Adresse e-mail',
                              value: user.email,
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'Langue native',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 10),
                            SegmentedChoice<AppLanguage>(
                              selected: controller.language,
                              onChanged: controller.setLanguage,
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
                            const SizedBox(height: 8),
                            Text(
                              'La langue que tu parles, utilisée pour la '
                              'traduction automatique et la voix.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 22),
                            Text(
                              'Mode de discussion',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 10),
                            SegmentedChoice<InteractionMode>(
                              selected: controller.mode,
                              onChanged: controller.setMode,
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
                            const SizedBox(height: 8),
                            Text(
                              'Texte : tu écris tes messages. Vocal : tu les '
                              'dictes à la voix.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                      child: Column(
                        children: [
                          AuthPrimaryButton(
                            label: 'Continuer',
                            onPressed: _continue,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _signingOut ? null : _signOut,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: scheme.error,
                              side: BorderSide(
                                color: scheme.error.withValues(alpha: 0.4),
                              ),
                            ),
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: Text(
                              _signingOut ? 'Déconnexion…' : 'Se déconnecter',
                            ),
                          ),
                        ],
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

class _Avatar extends StatelessWidget {
  const _Avatar({required this.initials, required this.onTap});

  final String initials;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SizedBox(
        width: 120,
        height: 120,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 108,
              height: 108,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primaryContainer,
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                initials,
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Semantics(
                button: true,
                label: 'Changer la photo de profil',
                child: Material(
                  color: scheme.primary,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.all(9),
                      child: Icon(
                        Icons.photo_camera_outlined,
                        size: 18,
                        color: scheme.onPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Champ informatif non éditable, au rendu des champs de la maquette.
class _InfoField extends StatelessWidget {
  const _InfoField({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color:
            theme.inputDecorationTheme.fillColor ?? scheme.surfaceContainerLow,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value.isEmpty ? '—' : value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
