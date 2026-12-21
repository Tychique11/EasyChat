import 'dart:async';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

class VoiceService {
  VoiceService({SpeechToText? speechToText, FlutterTts? flutterTts})
    : _speech = speechToText ?? SpeechToText(),
      _tts = flutterTts ?? FlutterTts();

  final SpeechToText _speech;
  final FlutterTts _tts;

  bool _speechInitialized = false;
  bool _ttsConfigured = false;

  /// Mapping pur de la langue applicative vers la locale STT / TTS.
  static String localeFor(AppLanguage language) => language.localeCode;

  /// Demande la permission micro. Retourne `false` si refusée ou refusée définitivement.
  Future<bool> requestMicrophonePermission() async {
    final status = await Permission.microphone.status;
    if (status.isGranted) {
      return true;
    }
    if (status.isPermanentlyDenied) {
      return false;
    }
    final requested = await Permission.microphone.request();
    return requested.isGranted;
  }

  /// Écoute une seule phrase et retourne la transcription, ou `null` si annulé.
  Future<String?> listenAndTranscribe(AppLanguage language) async {
    final granted = await requestMicrophonePermission();
    if (!granted) {
      return null;
    }

    if (!_speechInitialized) {
      _speechInitialized = await _speech.initialize();
      if (!_speechInitialized) {
        return null;
      }
    }

    final completer = Completer<String?>();
    String latestWords = '';

    void completeOnce(String? value) {
      if (!completer.isCompleted) {
        completer.complete(value);
      }
    }

    try {
      await _speech.listen(
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          partialResults: true,
          localeId: localeFor(language),
        ),
        onResult: (SpeechRecognitionResult result) {
          latestWords = result.recognizedWords.trim();
          if (result.finalResult) {
            completeOnce(latestWords.isEmpty ? null : latestWords);
          }
        },
      );

      final result = await completer.future.timeout(
        const Duration(seconds: 12),
        onTimeout: () => latestWords.isEmpty ? null : latestWords,
      );

      return result;
    } catch (_) {
      return latestWords.isEmpty ? null : latestWords;
    } finally {
      if (_speech.isListening) {
        await _speech.stop();
      }
    }
  }

  /// Lit un texte à voix haute dans la langue cible. Ne fait rien si vide.
  Future<void> speak(String text, {required AppLanguage language}) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty) {
      return;
    }

    if (!_ttsConfigured) {
      await _tts.setSpeechRate(0.45);
      await _tts.awaitSpeakCompletion(true);
      _ttsConfigured = true;
    }

    await _tts.setLanguage(localeFor(language));
    await _tts.speak(cleaned);
  }

  /// Arrête immédiatement toute lecture TTS en cours.
  Future<void> stopSpeaking() async {
    await _tts.stop();
  }
}
