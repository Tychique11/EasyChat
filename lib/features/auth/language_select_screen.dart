import 'dart:async';

import 'package:flutter/material.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/profile/language_controller.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/theme/app_theme.dart';
import 'package:easy_chat/theme/easy_chat_chrome.dart';

/// Choix de la langue avant inscription/connexion (maquettes HTML Langue clair & sombre).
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
    final ctrl = maybeRead<LanguageController>(context);
    // Confirmer la langue détectée du téléphone sans la figer comme choix
    // manuel : seule une sélection explicite devient prioritaire.
    final keepAuto =
        ctrl != null && ctrl.isAutoDetected && ctrl.language == _selected;
    if (!keepAuto) {
      await _choose(_selected);
    }
    if (!mounted) return;
    Navigator.of(context).pushNamed(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final ctrl = maybeRead<LanguageController>(context);
    final systemLang = LanguageController.detectSystemLanguage();
    final canPop = Navigator.of(context).canPop();

    return EasyChatHeaderSheet(
      header: Align(
        alignment: Alignment.centerLeft,
        child: EasyChatHeaderTitle(
          title: strings.chooseLanguage,
          subtitle: strings.chooseLanguageSubtitle,
          showBack: canPop,
          backTooltip: strings.back,
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                itemCount: AppLanguage.values.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final lang = AppLanguage.values[index];
                  final selected = lang == _selected;
                  final auto =
                      ctrl?.isAutoDetected == true &&
                      lang == systemLang &&
                      !selected;

                  return EasyChatCard(
                    onTap: () => unawaited(_choose(lang)),
                    borderRadius: 16,
                    borderColor: selected
                        ? context.ecPrimary
                        : context.ecBorder,
                    borderWidth: selected ? 2 : 1,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: SizedBox(
                      height: 48,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              lang.displayName,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: context.ecText,
                              ),
                            ),
                          ),
                          if (auto)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Text(
                                strings.autoDetectedShort,
                                style: TextStyle(
                                  color: context.ecMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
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
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: EasyChatPillButton(
                label: strings.continueLabel,
                onPressed: _continue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
