import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// Lit un provider s'il existe, sans lever d'exception s'il est absent.
///
/// Permet aux écrans du Membre 2 de fonctionner aussi bien branchés par le
/// Membre 1 (`ChangeNotifierProvider`) qu'en isolation / en test.
T? maybeRead<T>(BuildContext context) {
  try {
    return Provider.of<T>(context, listen: false);
  } on ProviderNotFoundException {
    return null;
  }
}

/// Écoute un provider s'il existe, sans lever d'exception s'il est absent.
T? maybeWatch<T>(BuildContext context) {
  try {
    return Provider.of<T>(context);
  } on ProviderNotFoundException {
    return null;
  }
}
