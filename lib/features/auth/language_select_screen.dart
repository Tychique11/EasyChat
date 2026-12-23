import 'dart:async';

import 'package:flutter/material.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/profile/language_controller.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';

/// Choix de la langue avant inscription/connexion.
///
/// La langue du système est détectée automatiquement et présélectionnée ;
/// toucher une langue applique immédiatement l'interface dans cette langue.
class LanguageSelectScreen extends StatefulWidget {
  const LanguageSelectScreen({super.key});

  @override
  State<LanguageSelectScreen> createState() => _LanguageSelectScreenState();
}

class _LanguageSelectScreenState extends State<LanguageSelectScreen> {
  AppLanguage _selected = LanguageController.detectSystemLanguage();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ctrl = maybeRead<LanguageController>(context);
    if (ctrl != null) _selected = ctrl.language;
  }

  Future<void> _choose(AppLanguage lang) async {
    setState(() => _selected = lang);
    final ctrl = maybeRead<LanguageController>(context);
    await ctrl?.setLanguage(lang);
  }

  Future<void> _continue() async {
    await _choose(_selected);
    if (!mounted) return;
    Navigator.of(context).pushNamed(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ctrl = maybeRead<LanguageController>(context);
    final systemLang = LanguageController.detectSystemLanguage();
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              Text(
                strings.chooseLanguage,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                strings.chooseLanguageSubtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ListView.separated(
                  itemCount: AppLanguage.values.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final lang = AppLanguage.values[index];
                    final selected = lang == _selected;
                    final auto =
                        ctrl?.isAutoDetected == true &&
                        lang == systemLang &&
                        !selected;
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => unawaited(_choose(lang)),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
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
                            Expanded(
                              child: Text(
                                lang.displayName,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (auto)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Text(
                                  strings.autoDetectedShort,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            if (selected)
                              Icon(
                                Icons.check_circle_rounded,
                                color: scheme.primary,
                                size: 20,
                              )
                            else
                              Icon(
                                Icons.circle_outlined,
                                color: scheme.outline,
                                size: 20,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _continue,
                  child: Text(strings.continueLabel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
