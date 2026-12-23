import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';

import 'firebase_live_transcription_service.dart';
import 'local_audio_recorder.dart';

/// Service vocal unifié : transcription Firebase Live + synthèse TTS.
///
/// Les anciens appels STT système ont été retirés. La transcription de notes
/// utilise maintenant un unique flux PCM 16 kHz mono, partagé avec le fichier.
class VoiceService {
  VoiceService({FlutterTts? flutterTts}) : _tts = flutterTts ?? FlutterTts();

  final FlutterTts _tts;
  bool _ttsConfigured = false;

  static String localeFor(AppLanguage language) => language.localeCode;

  Future<bool> requestMicrophonePermission() async {
    final status = await Permission.microphone.status;
    if (status.isGranted) return true;
    if (status.isPermanentlyDenied) return false;
    return (await Permission.microphone.request()).isGranted;
  }

  /// Transcription ponctuelle basée sur Firebase AI Live.
  ///
  /// Cette méthode ouvre l’enregistreur PCM local, envoie les chunks à Live et
  /// retourne le texte reçu. Elle ne doit jamais supprimer une note déjà
  /// enregistrée si la connexion Live échoue.
  Future<String?> listenAndTranscribe(AppLanguage language) async {
    final recorder = LocalAudioRecorder();
    final live = FirebaseLiveTranscriptionService();
    String latest = '';

    final session = await recorder.start();
    if (session == null) {
      await live.dispose();
      await recorder.dispose();
      return null;
    }

    final transcriptSub = live.transcript.listen((text) {
      latest = text;
    });
    live.errors.listen((error) {
      // La Live API est optionnelle : l’enregistrement reste utilisable.
      // ignore: avoid_print
      print('EasyChat Live transcription error: $error');
    });

    await live.connect();
    session.pcm.listen((chunk) {
      live.sendPcm(chunk);
    });

    await Future<void>.delayed(const Duration(seconds: 12));
    await transcriptSub.cancel();
    await live.disconnect();
    await recorder.stop();
    await recorder.dispose();
    await live.dispose();

    final cleaned = latest.trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  Future<void> speak(String text, {required AppLanguage language}) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return;

    if (!_ttsConfigured) {
      await _tts.setSpeechRate(0.45);
      await _tts.awaitSpeakCompletion(true);
      _ttsConfigured = true;
    }

    await _tts.setLanguage(localeFor(language));
    await _tts.speak(cleaned);
  }

  Future<void> stopSpeaking() async {
    await _tts.stop();
  }
}
