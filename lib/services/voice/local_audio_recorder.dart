import 'dart:async';
import 'dart:typed_data';

import 'package:audio_session/audio_session.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

class LocalVoiceRecording {
  LocalVoiceRecording({required this.startedAt, required this.recorder});

  final DateTime startedAt;
  final AudioRecorder recorder;

  final StreamController<Uint8List> _pcmController =
      StreamController<Uint8List>.broadcast();
  final StreamController<Duration> _durationController =
      StreamController<Duration>.broadcast();

  Timer? _timer;
  Duration elapsed = Duration.zero;
  bool active = true;

  Stream<Uint8List> get pcm => _pcmController.stream;
  Stream<Duration> get duration => _durationController.stream;

  void addPcm(Uint8List bytes) {
    if (active && !_pcmController.isClosed) _pcmController.add(bytes);
  }

  void tick(Duration value) {
    elapsed = value;
    if (active && !_durationController.isClosed) {
      _durationController.add(value);
    }
  }

  Future<void> close() async {
    active = false;
    _timer?.cancel();
    if (!_pcmController.isClosed) await _pcmController.close();
    if (!_durationController.isClosed) await _durationController.close();
  }
}

/// Enregistreur vocal local conforme à l'étape 2 : PCM 16 kHz mono,
/// une seule source pour audio + transcription, limite 2 minutes.
class LocalAudioRecorder {
  LocalAudioRecorder({AudioRecorder? recorder})
    : _recorder = recorder ?? AudioRecorder();

  final AudioRecorder _recorder;
  LocalVoiceRecording? _session;
  StreamSubscription<Uint8List>? _pcmSubscription;
  Timer? _limitTimer;
  bool _isRecording = false;
  bool _isPaused = false;

  static const Duration maxDuration = Duration(minutes: 2);

  bool get isRecording => _isRecording;
  bool get isPaused => _isPaused;

  Future<bool> requestPermission() async {
    final status = await Permission.microphone.status;
    if (status.isGranted) return true;
    if (status.isPermanentlyDenied) return false;
    return (await Permission.microphone.request()).isGranted;
  }

  Future<LocalVoiceRecording?> start() async {
    if (!await requestPermission()) return null;

    _limitTimer?.cancel();
    _session = LocalVoiceRecording(
      startedAt: DateTime.now(),
      recorder: _recorder,
    );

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

    _pcmSubscription?.cancel();
    _pcmSubscription = pcm.listen(_session!.addPcm);
    _isRecording = true;
    _isPaused = false;

    _limitTimer?.cancel();
    final startedAt = _session!.startedAt;
    _limitTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final elapsed = DateTime.now().difference(startedAt);
      _session?.tick(elapsed);
      if (elapsed >= maxDuration) {
        _limitTimer?.cancel();
      }
    });

    return _session;
  }

  Future<void> pause() async {
    await _recorder.pause();
    _isPaused = true;
  }

  Future<void> resume() async {
    await _recorder.resume();
    _isPaused = false;
  }

  Future<String?> stop() async {
    final path = await _recorder.stop();
    _limitTimer?.cancel();
    await _pcmSubscription?.cancel();
    await _session?.close();
    _session = null;
    _isRecording = false;
    _isPaused = false;
    return path;
  }

  Future<void> cancel() async {
    await _recorder.cancel();
    _limitTimer?.cancel();
    await _pcmSubscription?.cancel();
    await _session?.close();
    _session = null;
    _isRecording = false;
    _isPaused = false;
  }

  Future<void> dispose() async {
    await cancel();
    await _recorder.dispose();
  }
}
