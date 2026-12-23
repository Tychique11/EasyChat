import 'package:flutter/material.dart';

import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/auth_service.dart';
import 'package:easy_chat/features/profile/initials.dart';
import 'package:easy_chat/features/profile/language_controller.dart';
import 'package:easy_chat/features/profile/language_picker.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/theme/app_theme.dart';
import 'package:easy_chat/theme/easy_chat_chrome.dart';

/// Profil : nom, e-mail, avatar à initiales et langue native.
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
    final controller = _controller;

    if (controller == null) {
      return const Scaffold(body: SizedBox.shrink());
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final user = controller.user ?? widget.user ?? SampleData.me;
        return EasyChatHeaderSheet(
          header: EasyChatHeaderTitle(
            title: 'Ton profil',
            subtitle: 'Choisis la langue que tu parles.',
            showBack: true,
            onBack: () => Navigator.of(context).maybePop(),
            trailing: EasyChatHeaderCircleButton(
              icon: Icons.tune_rounded,
              tooltip: 'Paramètres',
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.settings),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Avatar(
                              initials: initialsFor(user.name),
                              photoUrl: user.photoUrl,
                              onTap: _photoNotAvailable,
                            ),
                            const SizedBox(height: 24),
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
                            const SizedBox(height: 20),
                            Text(
                              'Langue native',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: context.ecText,
                              ),
                            ),
                            const SizedBox(height: 10),
                            LanguagePicker(
                              value: controller.language,
                              onChanged: controller.setLanguage,
                              label: 'Choisir une langue',
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'La langue que tu parles, utilisée pour la '
                              'traduction automatique et la voix.',
                              style: TextStyle(
                                fontSize: 13,
                                color: context.ecMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: Column(
                        children: [
                          EasyChatPillButton(
                            label: 'Continuer',
                            onPressed: _continue,
                          ),
                          const SizedBox(height: 10),
                          EasyChatPillButton(
                            label:
                                _signingOut ? 'Déconnexion…' : 'Se déconnecter',
                            primary: false,
                            loading: _signingOut,
                            onPressed: _signingOut ? null : _signOut,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.initials,
    required this.onTap,
    this.photoUrl,
  });

  final String initials;
  final String? photoUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        children: [
          EasyChatAvatar(
            label: initials,
            size: 104,
            fontSize: 32,
            photoUrl: photoUrl,
          ),
          const SizedBox(height: 12),
          Semantics(
            button: true,
            label: 'Changer la photo de profil',
            child: Material(
              color: context.ecSurface,
              shape: CircleBorder(
                side: BorderSide(color: context.ecBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(
                    Icons.camera_alt_outlined,
                    size: 20,
                    color: context.ecText,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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
    return EasyChatCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 22, color: context.ecMuted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: context.ecMuted),
                ),
                const SizedBox(height: 2),
                Text(
                  value.isEmpty ? '—' : value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.ecText,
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
