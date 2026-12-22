import 'package:flutter/material.dart';

import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/auth_service.dart';
import 'package:easy_chat/features/profile/initials.dart';
import 'package:easy_chat/features/profile/language_controller.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/models/app_user.dart';

/// Étapes après inscription : photo (optionnelle) puis sexe puis date de naissance.
class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key, this.user, this.authService});

  final AppUser? user;
  final AuthService? authService;

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  int _step = 0; // 0 photo, 1 gender, 2 birthday
  String? _gender;
  DateTime? _birthDate;
  bool _saving = false;

  static const _total = 3;

  AppUser get _user =>
      widget.user ??
      maybeRead<LanguageController>(context)?.user ??
      const AppUser(id: '', name: 'Utilisateur', email: '');

  void _next() {
    if (_step < _total - 1) {
      setState(() => _step++);
    } else {
      _finish();
    }
  }

  Future<void> _skip() async {
    if (_step < _total - 1) {
      setState(() => _step++);
    } else {
      _finish();
    }
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    // Best-effort local update; real persistence can be added when profile editing is wired.
    final ctrl = maybeRead<LanguageController>(context);
    final auth =
        widget.authService ?? maybeRead<AuthService>(context) ?? AuthService();
    final current = ctrl?.user ?? widget.user;
    if (ctrl != null && current != null) {
      final updated = current.copyWith(gender: _gender, birthDate: _birthDate);
      await ctrl.load(updated);
      try {
        await auth.updateProfileFields(
          uid: updated.id,
          gender: _gender,
          birthDate: _birthDate,
        );
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.feed, (route) => false);
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Date de naissance',
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final progress = (_step + 1) / _total;
    final user = _user;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: scheme.surfaceContainerHighest,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: _saving ? null : _skip,
                    child: const Text('Ignorer'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (_step == 0) ...[
                Text(
                  'Ajoute une photo de profil',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Aide tes amis à te reconnaître. Tu peux ignorer cette étape.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 32),
                Center(
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 56,
                        backgroundColor: scheme.primaryContainer,
                        child: Text(
                          initialsFor(user.name),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: scheme.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: InkWell(
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Ajout photo disponible bientôt.',
                                ),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.camera_alt_rounded,
                              color: scheme.onPrimary,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (_step == 1) ...[
                Text(
                  'Ton sexe',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Cette information aide à personnaliser ton profil.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                _option(
                  context,
                  label: 'Femme',
                  value: 'female',
                  icon: Icons.female_rounded,
                ),
                const SizedBox(height: 10),
                _option(
                  context,
                  label: 'Homme',
                  value: 'male',
                  icon: Icons.male_rounded,
                ),
                const SizedBox(height: 10),
                _option(
                  context,
                  label: 'Autre',
                  value: 'other',
                  icon: Icons.person_outline_rounded,
                ),
              ] else ...[
                Text(
                  'Ta date de naissance',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Pour une expérience plus personnelle.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                InkWell(
                  onTap: _pickBirthDate,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.cake_outlined, color: scheme.primary),
                        const SizedBox(width: 12),
                        Text(
                          _birthDate == null
                              ? 'Choisir une date'
                              : '${_birthDate!.day.toString().padLeft(2, '0')}/${_birthDate!.month.toString().padLeft(2, '0')}/${_birthDate!.year}',
                          style: theme.textTheme.bodyLarge,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _next,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_step == _total - 1 ? 'Terminer' : 'Continuer'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _option(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _gender == value;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() => _gender = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer.withValues(alpha: 0.45)
              : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? scheme.primary
                : scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? scheme.primary : scheme.outline,
            ),
          ],
        ),
      ),
    );
  }
}
