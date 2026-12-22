import 'package:flutter/material.dart';

import 'package:easy_chat/core/enums/app_enums.dart';

/// Sélecteur de langue native compatible avec les 10 langues supportées.
///
/// Un menu déroulant remplace les anciens segments FR/EN devenus trop étroits.
class LanguagePicker extends StatelessWidget {
  const LanguagePicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Langue',
    this.compact = false,
  });

  final AppLanguage value;
  final ValueChanged<AppLanguage> onChanged;
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return DropdownButtonFormField<AppLanguage>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.language_rounded),
        border: const OutlineInputBorder(),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 14,
          vertical: compact ? 8 : 12,
        ),
        isDense: compact,
      ),
      isExpanded: true,
      items: <DropdownMenuItem<AppLanguage>>[
        for (final language in AppLanguage.values)
          DropdownMenuItem<AppLanguage>(
            value: language,
            child: Text(language.displayName),
          ),
      ],
      onChanged: (language) {
        if (language != null) {
          onChanged(language);
        }
      },
    );
  }
}
