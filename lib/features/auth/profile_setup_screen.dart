import 'dart:async';

import 'package:flutter/material.dart';

import 'package:easy_chat/core/l10n/app_strings.dart';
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

  void _back() {
    if (_step > 0) {
      setState(() => _step--);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _next() {
    if (_step < _total - 1) {
      setState(() => _step++);
    } else {
      unawaited(_finish());
    }
  }

  Future<void> _skip() async {
    if (_step < _total - 1) {
      setState(() => _step++);
    } else {
      await _finish();
    }
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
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

  Future<void> _pickBirthDate(AppStrings strings) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: strings.selectBirthDate,
      locale:
          maybeRead<LanguageController>(context)?.locale ??
          const Locale('fr', 'FR'),
    );
    if (picked != null && mounted) setState(() => _birthDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final progress = (_step + 1) / _total;
    final user = _user;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: _saving ? null : _back,
                    tooltip: strings.back,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  ),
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
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: _saving ? null : _skip,
                    child: Text(strings.skip),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (_step == 0) ...[
                Text(
                  strings.addPhoto,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  strings.addPhotoSubtitle,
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
                              SnackBar(content: Text(strings.photoSoon)),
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
                  strings.yourGender,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  strings.genderSubtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                _option(
                  context,
                  label: strings.female,
                  value: 'female',
                  icon: Icons.female_rounded,
                ),
                const SizedBox(height: 10),
                _option(
                  context,
                  label: strings.male,
                  value: 'male',
                  icon: Icons.male_rounded,
                ),
                const SizedBox(height: 10),
                _option(
                  context,
                  label: strings.other,
                  value: 'other',
                  icon: Icons.person_outline_rounded,
                ),
              ] else ...[
                Text(
                  strings.yourBirthDate,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  strings.birthDateSubtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                InkWell(
                  onTap: () => unawaited(_pickBirthDate(strings)),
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
                              ? strings.chooseDate
                              : '${_birthDate!.day.toString().padLeft(2, '0')}/${_birthDate!.month.toString().padLeft(2, '0')}/${_birthDate!.year}',
                          style: theme.textTheme.bodyLarge,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const Spacer(),
              Row(
                children: [
                  if (_step > 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: OutlinedButton(
                        onPressed: _saving ? null : _back,
                        child: Text(strings.back),
                      ),
                    ),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _next,
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              _step == _total - 1
                                  ? strings.finish
                                  : strings.continueLabel,
                            ),
                    ),
                  ),
                ],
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
