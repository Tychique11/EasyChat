import 'package:flutter/material.dart';

/// Une option d'un [SegmentedChoice].
class ChoiceOption<T> {
  const ChoiceOption({
    required this.value,
    required this.label,
    this.icon,
    this.code,
  });

  final T value;
  final String label;

  /// Icône affichée à gauche du libellé.
  final IconData? icon;

  /// Code court (« FR », « EN ») affiché dans une pastille à la place de
  /// l'icône, comme sur la maquette du profil.
  final String? code;
}

/// Sélecteur segmenté arrondi, réutilisé par le profil et les réglages.
///
/// Le segment actif est rempli avec `colorScheme.primary` ; les autres restent
/// transparents sur un fond `surfaceContainerHighest`.
class SegmentedChoice<T> extends StatelessWidget {
  const SegmentedChoice({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<ChoiceOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: const BorderRadius.all(Radius.circular(16)),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: _Segment(
                selected: option.value == selected,
                onTap: () => onChanged(option.value),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (option.code != null)
                      _CodeBadge(
                        code: option.code!,
                        selected: option.value == selected,
                      )
                    else if (option.icon != null)
                      Icon(
                        option.icon,
                        size: 18,
                        color: option.value == selected
                            ? scheme.onPrimary
                            : scheme.onSurfaceVariant,
                      ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        option.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: option.value == selected
                              ? scheme.onPrimary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? scheme.primary : Colors.transparent,
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _CodeBadge extends StatelessWidget {
  const _CodeBadge({required this.code, required this.selected});

  final String code;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(
          color: selected
              ? scheme.onPrimary.withValues(alpha: 0.75)
              : scheme.outline,
        ),
        borderRadius: const BorderRadius.all(Radius.circular(5)),
      ),
      child: Text(
        code,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
