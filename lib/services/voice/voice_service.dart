import 'dart:async';
import 'dart:typed_data';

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

  /// Locale BCP 47 transmise au moteur TTS (`fr-FR`, `en-US`, …).
  ///
  /// Le moteur natif attend des tirets : avec un underscore, Android peut
  /// conserver la voix par défaut (souvent anglaise) pour du texte français.
  static String localeFor(AppLanguage language) => language.ttsLocaleCode;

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
  /// enregistrée si la connexion Live échoue. Tous les abonnements et le micro
  /// sont libérés dans `finally`, même en cas d'erreur ou d'annulation.
  Future<String?> listenAndTranscribe(AppLanguage language) async {
    final recorder = LocalAudioRecorder();
    final live = FirebaseLiveTranscriptionService();
    StreamSubscription<String>? transcriptSub;
    StreamSubscription<Object?>? errorSub;
    StreamSubscription<Uint8List>? pcmSub;
    String latest = '';

    try {
      final session = await recorder.start();
      if (session == null) {
        return null;
      }

      transcriptSub = live.transcript.listen((text) {
        latest = text;
      });
      errorSub = live.errors.listen((error) {
        // La Live API est optionnelle : l’enregistrement reste utilisable.
        // ignore: avoid_print
        print('EasyChat Live transcription error: $error');
      });

      final connected = await live.connect();
      if (!connected) {
        return null;
      }
      pcmSub = session.pcm.listen((chunk) {
        unawaited(live.sendPcm(chunk));
      });

      await Future<void>.delayed(const Duration(seconds: 12));

      final cleaned = latest.trim();
      return cleaned.isEmpty ? null : cleaned;
    } finally {
      await pcmSub?.cancel();
      await transcriptSub?.cancel();
      await errorSub?.cancel();
      await live.disconnect();
      await live.dispose();
      await recorder.stop();
      await recorder.dispose();
    }
  }

  /// Vérifie qu'une voix est disponible et installée pour [language].
  Future<bool> hasVoice(AppLanguage language) async {
    final locale = localeFor(language);
    try {
      final available = await _tts.isLanguageAvailable(locale);
      if (available == false || available == 0) return false;
    } catch (_) {
      // Certaines plateformes (web/desktop) n'exposent pas cette méthode.
    }
    try {
      // Android uniquement : distingue une langue connue d'une voix
      // réellement installée (hors voix réseau).
      final installed = await _tts.isLanguageInstalled(locale);
      if (installed == false || installed == 0) return false;
    } catch (_) {
      // Non supporté sur iOS/web : on se fie au contrôle précédent.
    }
    return true;
  }

  /// Lit [text] avec la voix correspondant exactement à [language].
  ///
  /// Retourne `false` si aucune voix n'est installée pour cette langue : les
  /// écrans affichent alors un avertissement au lieu de lire le texte avec
  /// une voix d'une autre langue.
  Future<bool> speak(String text, {required AppLanguage language}) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return true;

    try {
      if (!_ttsConfigured) {
        await _tts.setSpeechRate(0.45);
        await _tts.awaitSpeakCompletion(true);
        _ttsConfigured = true;
      }

      if (!await hasVoice(language)) {
        return false;
      }

      final locale = localeFor(language);
      // Toujours re-sélectionner la voix avant chaque lecture : la langue du
      // texte lu peut changer d'un message à l'autre.
      final setResult = await _tts.setLanguage(locale);
      if (setResult == false || setResult == 0) {
        return false;
      }

      final result = await _tts.speak(cleaned);
      return result != false && result != 0;
    } catch (_) {
      // Plugin TTS indisponible ou erreur du moteur : prévenir l'utilisateur.
      return false;
    }
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {
      // Aucun moteur TTS disponible : rien à arrêter.
    }
  }
}
