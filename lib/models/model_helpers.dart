import 'package:cloud_firestore/cloud_firestore.dart';

/// Convertit les dates Firestore / ISO / DateTime en DateTime local.
DateTime? readDate(Object? value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

/// Petit helper pour éviter les `map['x'] as String?` partout.
String? readString(Object? value) => value?.toString();
