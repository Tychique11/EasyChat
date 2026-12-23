import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<File> _cacheFile(String messageId) async {
  final root = await getTemporaryDirectory();
  final folder = Directory('${root.path}${Platform.pathSeparator}voice_notes');
  if (!await folder.exists()) {
    await folder.create(recursive: true);
  }
  final safeId = messageId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  return File('${folder.path}${Platform.pathSeparator}$safeId.wav');
}

Future<Uint8List?> readCachedVoiceNote(String messageId) async {
  try {
    final file = await _cacheFile(messageId);
    if (!await file.exists()) return null;
    return await file.readAsBytes();
  } catch (_) {
    return null;
  }
}

Future<void> writeCachedVoiceNote(String messageId, Uint8List bytes) async {
  try {
    final file = await _cacheFile(messageId);
    await file.writeAsBytes(bytes, flush: true);
  } catch (_) {
    // Le cache est une optimisation : une erreur disque ne doit pas empêcher
    // la lecture depuis Firestore.
  }
}
