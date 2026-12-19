/// Initiales d'affichage pour les avatars (aucune photo : Firebase Storage
/// n'est pas utilisé sur le plan Spark).
///
/// - « Léa Martin » → « LM »
/// - « Moi » → « M »
/// - chaîne vide → « ? »
String initialsFor(String name) {
  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) {
    return '?';
  }
  final first = words.first.substring(0, 1);
  if (words.length == 1) {
    return first.toUpperCase();
  }
  final last = words.last.substring(0, 1);
  return '$first$last'.toUpperCase();
}
