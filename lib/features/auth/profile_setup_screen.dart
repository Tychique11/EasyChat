import 'dart:async';

import 'package:flutter/material.dart';

import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/auth_service.dart';
import 'package:easy_chat/features/profile/initials.dart';
import 'package:easy_chat/features/profile/language_controller.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/theme/app_theme.dart';
import 'package:easy_chat/theme/easy_chat_chrome.dart';

/// Étapes après inscription : photo (optionnelle), sexe, puis date de naissance.
/// Fidèle aux maquettes HTML Photo / Sexe / Naissance (clair & sombre).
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
      initialDate: _birthDate ?? DateTime(now.year - 18, now.month, now.day),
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
    final progress = (_step + 1) / _total;
    final user = _user;
    final isDark = context.isDarkMode;

    final title = switch (_step) {
      0 => strings.addPhoto,
      1 => strings.yourGender,
      _ => strings.yourBirthDate,
    };
    final subtitle = switch (_step) {
      0 => strings.addPhotoSubtitle,
      1 => strings.genderSubtitle,
      _ => strings.birthDateSubtitle,
    };

    return EasyChatHeaderSheet(
      header: Align(
        alignment: Alignment.centerLeft,
        child: EasyChatHeaderTitle(
          title: title,
          subtitle: subtitle,
          showBack: true,
          backTooltip: strings.back,
          onBack: _saving ? null : _back,
          bottom: Row(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final fillWidth = (constraints.maxWidth * progress).clamp(
                      8.0,
                      constraints.maxWidth,
                    );
                    return Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: context.ecSoft,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      alignment: Alignment.centerLeft,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        width: fillWidth,
                        height: 8,
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkText : Colors.white,
                          borderRadius: BorderRadius.circular(4),
                          border: isDark
                              ? null
                              : Border.all(
                                  color: AppColors.lightOnSoft,
                                  width: 1,
                                ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 14),
              SizedBox(
                height: 44,
                child: TextButton(
                  onPressed: _saving ? null : _skip,
                  style: TextButton.styleFrom(
                    foregroundColor: context.ecHeaderFg,
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(strings.skip),
                ),
              ),
            ],
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_step == 0) ...[
                const SizedBox(height: 40),
                Center(
                  child: Column(
                    children: [
                      EasyChatAvatar(
                        label: initialsFor(user.name),
                        size: 150,
                        fontSize: 40,
                        photoUrl: user.photoUrl,
                      ),
                      const SizedBox(height: 16),
                      Semantics(
                        button: true,
                        label: strings.addPhoto,
                        child: Material(
                          color: context.ecSurface,
                          shape: CircleBorder(
                            side: BorderSide(color: context.ecBorder),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(strings.photoSoon)),
                              );
                            },
                            child: SizedBox(
                              width: 56,
                              height: 56,
                              child: Icon(
                                Icons.camera_alt_outlined,
                                color: context.ecText,
                                size: 24,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (_step == 1) ...[
                _option(context, label: strings.female, value: 'female'),
                const SizedBox(height: 12),
                _option(context, label: strings.male, value: 'male'),
                const SizedBox(height: 12),
                _option(context, label: strings.other, value: 'other'),
              ] else ...[
                EasyChatCard(
                  onTap: () => unawaited(_pickBirthDate(strings)),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SizedBox(
                    height: 64,
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 24,
                          color: context.ecText,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            _birthDate == null
                                ? strings.chooseDate
                                : '${_birthDate!.day.toString().padLeft(2, '0')}/${_birthDate!.month.toString().padLeft(2, '0')}/${_birthDate!.year}',
                            style: TextStyle(
                              fontSize: 16,
                              color: context.ecText,
                              fontWeight: _birthDate == null
                                  ? FontWeight.w400
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const Spacer(),
              EasyChatPillButton(
                label: _step == _total - 1
                    ? strings.finish
                    : strings.continueLabel,
                loading: _saving,
                onPressed: _saving ? null : _next,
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
  }) {
    final selected = _gender == value;
    return EasyChatCard(
      onTap: () => setState(() => _gender = value),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      borderColor: selected ? context.ecPrimary : context.ecBorder,
      borderWidth: selected ? 2 : 1,
      child: SizedBox(
        height: 64,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: context.ecText,
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              size: 22,
              color: selected ? context.ecPrimary : context.ecMuted,
            ),
          ],
        ),
      ),
    );
  }
}
