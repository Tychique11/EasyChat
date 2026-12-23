import 'dart:async';
import 'dart:typed_data';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/features/call/call_service.dart';
import 'package:easy_chat/services/voice/firebase_live_transcription_service.dart';
import 'package:easy_chat/services/voice/local_audio_recorder.dart';

/// Session de transcription/traduction pendant un appel.
///
/// Un seul flux PCM est ouvert pour la durée de la session. [stop] libère
/// systématiquement le micro, l'enregistreur, la session Live et **tous** les
/// abonnements ([LocalVoiceRecording.pcm], transcription et erreurs Live).
class CallTranscriptionSession {
  CallTranscriptionSession({
    required this.callId,
    required this.language,
    required this.callService,
    LocalAudioRecorder Function()? recorderFactory,
    FirebaseLiveTranscriptionService Function()? liveFactory,
    this.systemInstruction,
    this.onError,
  }) : _recorderFactory = recorderFactory ?? LocalAudioRecorder.new,
       _liveFactory = liveFactory ?? FirebaseLiveTranscriptionService.new;

  final String callId;
  final AppLanguage language;
  final CallService callService;
  final String? systemInstruction;
  final void Function(String message)? onError;

  final LocalAudioRecorder Function() _recorderFactory;
  final FirebaseLiveTranscriptionService Function() _liveFactory;

  LocalAudioRecorder? _recorder;
  FirebaseLiveTranscriptionService? _live;
  StreamSubscription<Uint8List>? _pcmSub;
  StreamSubscription<String>? _transcriptSub;
  StreamSubscription<Object?>? _errorSub;
  Timer? _sendDebounce;
  String _accumulated = '';
  bool _active = false;
  bool _starting = false;

  bool get isActive => _active;

  /// Ouvre le micro puis la session Live. Retourne `true` si tout est prêt.
  Future<bool> start() async {
    if (_active || _starting) return _active;
    _starting = true;
    _accumulated = '';
    try {
      final recorder = _recorderFactory();
      _recorder = recorder;
      final recording = await recorder.start();
      if (recording == null) {
        await stop();
        onError?.call('Micro indisponible pour la transcription.');
        return false;
      }

      final live = _liveFactory();
      _live = live;

      _transcriptSub = live.transcript.listen((text) {
        if (!_active && !_starting) return;
        if (text.isEmpty) return;
        _accumulated += text;
        _scheduleSend();
      });
      _errorSub = live.errors.listen((error) {
        if (_starting || _active) {
          onError?.call('Transcription indisponible.');
        }
      });

      final connected = await live.connect(
        systemInstruction: systemInstruction,
      );
      if (!connected) {
        await stop();
        onError?.call('Connexion à la transcription impossible.');
        return false;
      }

      _pcmSub = recording.pcm.listen((chunk) {
        if (!_active) return;
        unawaited(live.sendPcm(chunk));
      });
      _active = true;
      return true;
    } catch (_) {
      await stop();
      onError?.call('Transcription indisponible.');
      return false;
    } finally {
      _starting = false;
    }
  }

  void _scheduleSend() {
    _sendDebounce?.cancel();
    _sendDebounce = Timer(const Duration(milliseconds: 900), () {
      if (!_active) return;
      final text = _accumulated.trim();
      if (text.isEmpty) return;
      unawaited(
        callService.sendTranscription(
          callId: callId,
          text: text,
          language: language,
        ),
      );
    });
  }

  /// Coupe la transcription et libère toutes les ressources audio.
  Future<void> stop() async {
    _active = false;
    _starting = false;
    _sendDebounce?.cancel();
    _sendDebounce = null;

    final pcmSub = _pcmSub;
    final transcriptSub = _transcriptSub;
    final errorSub = _errorSub;
    _pcmSub = null;
    _transcriptSub = null;
    _errorSub = null;
    await _safeCancel(pcmSub);
    await _safeCancel(transcriptSub);
    await _safeCancel(errorSub);

    final live = _live;
    _live = null;
    if (live != null) {
      try {
        await live.disconnect();
      } catch (_) {}
      try {
        await live.dispose();
      } catch (_) {}
    }

    final recorder = _recorder;
    _recorder = null;
    if (recorder != null) {
      try {
        await recorder.cancel();
      } catch (_) {}
      try {
        await recorder.dispose();
      } catch (_) {}
    }
  }

  Future<void> dispose() => stop();

  static Future<void> _safeCancel(StreamSubscription<dynamic>? sub) async {
    if (sub == null) return;
    try {
      await sub.cancel();
    } catch (_) {}
  }
}
