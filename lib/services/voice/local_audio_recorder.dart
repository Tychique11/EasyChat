import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_session/audio_session.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

/// Session d'enregistrement PCM 16 kHz mono : conserve tout l'audio capturé
/// (même quand `stop()` de `record` ne renvoie pas de fichier en mode flux),
/// expose la durée réelle et le volume pour l'onde.
class LocalVoiceRecording {
  LocalVoiceRecording({required this.startedAt, required this.recorder});

  final DateTime startedAt;
  final AudioRecorder recorder;

  final StreamController<Uint8List> _pcmController =
      StreamController<Uint8List>.broadcast();
  final StreamController<Duration> _durationController =
      StreamController<Duration>.broadcast();
  final StreamController<double> _levelController =
      StreamController<double>.broadcast();
  final BytesBuilder _pcmBuffer = BytesBuilder(copy: false);

  Duration _elapsed = Duration.zero;
  bool active = true;
  bool reachedLimit = false;

  Stream<Uint8List> get pcm => _pcmController.stream;
  Stream<Duration> get duration => _durationController.stream;

  /// Niveau sonore normalisé (0..1) calculé sur chaque morceau PCM réel.
  Stream<double> get levels => _levelController.stream;

  /// Audio complet capturé depuis le début, en PCM 16 bits little-endian.
  Uint8List get pcmBytes => _pcmBuffer.toBytes();
  int get pcmLength => _pcmBuffer.length;
  Duration get elapsed => _elapsed;

  void addPcm(Uint8List bytes) {
    if (!active || bytes.isEmpty) return;
    _pcmBuffer.add(bytes);
    if (!_levelController.isClosed) {
      _levelController.add(_levelOf(bytes));
    }
    if (!_pcmController.isClosed) _pcmController.add(bytes);
  }

  void tick(Duration value) {
    final clamped = value > LocalAudioRecorder.maxDuration
        ? LocalAudioRecorder.maxDuration
        : value;
    if (clamped == _elapsed) return;
    _elapsed = clamped;
    if (!_durationController.isClosed) _durationController.add(_elapsed);
  }

  void markLimitReached() {
    reachedLimit = true;
    tick(LocalAudioRecorder.maxDuration);
  }

  static double _levelOf(Uint8List bytes) {
    if (bytes.length < 2) return 0;
    var sumSquares = 0.0;
    var samples = 0;
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      var sample = bytes[i] | (bytes[i + 1] << 8);
      if (sample >= 0x8000) sample -= 0x10000;
      final normalized = sample / 32768.0;
      sumSquares += normalized * normalized;
      samples++;
    }
    if (samples == 0) return 0;
    final rms = math.sqrt(sumSquares / samples);
    return (math.sqrt(rms) * 1.7).clamp(0.08, 1.0);
  }

  Future<void> close() async {
    active = false;
    if (!_pcmController.isClosed) await _pcmController.close();
    if (!_durationController.isClosed) await _durationController.close();
    if (!_levelController.isClosed) await _levelController.close();
  }
}

/// Enregistreur vocal local conforme à l'étape 2 : PCM 16 kHz mono, une seule
/// source pour l'audio, la transcription et l'onde, limite réelle 2 minutes.
class LocalAudioRecorder {
  LocalAudioRecorder({AudioRecorder? recorder})
    : _recorder = recorder ?? AudioRecorder();

  final AudioRecorder _recorder;
  LocalVoiceRecording? _session;
  StreamSubscription<Uint8List>? _pcmSubscription;
  Timer? _limitTimer;
  Stopwatch? _stopwatch;
  Future<String?>? _stopFuture;
  bool _isRecording = false;
  bool _isPaused = false;

  final StreamController<void> _maxDurationController =
      StreamController<void>.broadcast();

  static const Duration maxDuration = Duration(minutes: 2);

  bool get isRecording => _isRecording;
  bool get isPaused => _isPaused;

  /// Émis une seule fois quand la limite de 2 minutes arrête réellement la
  /// capture (l'écran peut alors envoyer la note).
  Stream<void> get maxDurationReached => _maxDurationController.stream;

  Future<bool> requestPermission() async {
    final status = await Permission.microphone.status;
    if (status.isGranted) return true;
    if (status.isPermanentlyDenied) return false;
    return (await Permission.microphone.request()).isGranted;
  }

  /// Ferme toute session précédente puis démarre une nouvelle capture PCM.
  Future<LocalVoiceRecording?> start() async {
    if (_session != null || _isRecording || _stopFuture != null) {
      await _runStop(cancel: true);
    }
    if (!await requestPermission()) return null;

    final session = LocalVoiceRecording(
      startedAt: DateTime.now(),
      recorder: _recorder,
    );
    _session = session;

    try {
      final audioSession = await AudioSession.instance;
      await audioSession.configure(
        const AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
          avAudioSessionCategoryOptions:
              AVAudioSessionCategoryOptions.defaultToSpeaker,
          avAudioSessionMode: AVAudioSessionMode.voiceChat,
        ),
      );
      await audioSession.setActive(true);

      final pcm = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          bitRate: 256000,
          autoGain: true,
          echoCancel: true,
          noiseSuppress: true,
          audioInterruption: AudioInterruptionMode.pause,
          audioRouteChange: AudioRouteChangeMode.pause,
          streamBufferSize: 4096,
        ),
      );

      await _pcmSubscription?.cancel();
      _pcmSubscription = pcm.listen((chunk) {
        if (!_isPaused) _session?.addPcm(chunk);
      });
      _isRecording = true;
      _isPaused = false;

      final stopwatch = Stopwatch()..start();
      _stopwatch = stopwatch;
      _limitTimer?.cancel();
      _limitTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        final current = _session;
        if (current == null || !_isRecording) {
          _limitTimer?.cancel();
          _limitTimer = null;
          return;
        }
        final elapsed = stopwatch.elapsed;
        current.tick(elapsed);
        if (elapsed >= maxDuration) {
          _limitTimer?.cancel();
          _limitTimer = null;
          current.markLimitReached();
          unawaited(_autoStopAtLimit());
        }
      });

      return session;
    } catch (_) {
      await _runStop(cancel: true);
      rethrow;
    }
  }

  Future<void> _autoStopAtLimit() async {
    if (!_isRecording && _session == null) return;
    await _runStop(cancel: false);
    if (!_maxDurationController.isClosed) _maxDurationController.add(null);
  }

  Future<void> pause() async {
    if (!_isRecording || _isPaused) return;
    await _recorder.pause();
    _stopwatch?.stop();
    _isPaused = true;
  }

  Future<void> resume() async {
    if (!_isRecording || !_isPaused) return;
    await _recorder.resume();
    _stopwatch?.start();
    _isPaused = false;
  }

  /// Arrête la capture. En mode `startStream`, le chemin retourné peut être
  /// `null` : l'audio reste disponible dans [LocalVoiceRecording.pcmBytes].
  Future<String?> stop() => _runStop(cancel: false);

  Future<void> cancel() async {
    await _runStop(cancel: true);
  }

  Future<void> dispose() async {
    await cancel();
    if (!_maxDurationController.isClosed) {
      await _maxDurationController.close();
    }
    await _recorder.dispose();
  }

  Future<String?> _runStop({required bool cancel}) {
    final existing = _stopFuture;
    if (existing != null) {
      return existing.then((_) => null);
    }
    final future = _doStop(cancel: cancel);
    _stopFuture = future;
    return future.whenComplete(() {
      if (identical(_stopFuture, future)) _stopFuture = null;
    });
  }

  Future<String?> _doStop({required bool cancel}) async {
    final session = _session;
    _limitTimer?.cancel();
    _limitTimer = null;
    _stopwatch?.stop();
    _stopwatch = null;
    if (session == null && !_isRecording) {
      _isPaused = false;
      return null;
    }

    _isPaused = false;
    String? path;
    try {
      if (cancel) {
        await _recorder.cancel();
      } else {
        path = await _recorder.stop();
      }
    } catch (_) {
      // Le flux PCM déjà reçu reste exploitable même si l'arrêt natif échoue.
    }

    if (!cancel) {
      // En mode `startStream`, les derniers morceaux peuvent arriver juste
      // après `stop()` : on les laisse remonter avant de couper l'abonnement.
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
    await _pcmSubscription?.cancel();
    _pcmSubscription = null;
    _session = null;
    _isRecording = false;
    _isPaused = false;
    await session?.close();
    return path;
  }
}
