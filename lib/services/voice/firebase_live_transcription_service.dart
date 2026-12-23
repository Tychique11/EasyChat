import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart';

/// Transcription en direct via Firebase AI Logic (Gemini Developer API).
///
/// Le même flux PCM 16 kHz mono est envoyé à cette session Live.
/// La réponse du modèle est ignorée : seule [transcript] est utilisée.
class FirebaseLiveTranscriptionService {
  FirebaseLiveTranscriptionService({this._app});

  final FirebaseApp? _app;
  LiveSession? _session;
  StreamSubscription<LiveServerResponse>? _receiveSubscription;

  final StreamController<String> _transcriptController =
      StreamController<String>.broadcast();
  final StreamController<Object?> _errorController =
      StreamController<Object?>.broadcast();

  String _accumulated = '';
  bool _connected = false;

  Stream<String> get transcript => _transcriptController.stream;
  Stream<Object?> get errors => _errorController.stream;
  bool get isConnected => _connected;

  /// Modèle Live stable recommandé par Firebase AI Logic pour Google AI.
  static const String liveModel = 'gemini-4-live';

  Future<bool> connect({String? systemInstruction}) async {
    await disconnect();

    try {
      final ai = FirebaseAI.googleAI(app: _app);
      final model = ai.liveGenerativeModel(
        model: liveModel,
        liveGenerationConfig: LiveGenerationConfig(
          responseModalities: const <ResponseModalities>[
            ResponseModalities.text,
          ],
          inputAudioTranscription: AudioTranscriptionConfig(),
        ),
      );

      _session = await model.connect();
      _connected = true;

      _receiveSubscription = _session!.receive().listen(
        (LiveServerResponse response) {
          final message = response.message;
          if (message is LiveServerContent) {
            final transcription = message.inputTranscription?.text;
            if (transcription != null && transcription.isNotEmpty) {
              _accumulated = transcription;
              if (!_transcriptController.isClosed) {
                _transcriptController.add(_accumulated);
              }
            }
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          _connected = false;
          if (!_errorController.isClosed) {
            _errorController.add(error);
          }
          // L’enregistrement local ne dépend pas de cette session.
        },
        cancelOnError: false,
      );

      return true;
    } catch (error) {
      _connected = false;
      if (!_errorController.isClosed) _errorController.add(error);
      return false;
    }
  }

  Future<void> sendPcm(Uint8List pcmChunk) async {
    if (!_connected || _session == null || pcmChunk.isEmpty) return;
    try {
      await _session!.sendAudioRealtime(InlineDataPart('audio/pcm', pcmChunk));
    } catch (error) {
      _connected = false;
      if (!_errorController.isClosed) _errorController.add(error);
    }
  }

  void resetTranscript() {
    _accumulated = '';
  }

  Future<void> disconnect() async {
    _connected = false;
    await _receiveSubscription?.cancel();
    _receiveSubscription = null;
    await _session?.close();
    _session = null;
  }

  Future<void> dispose() async {
    await disconnect();
    if (!_transcriptController.isClosed) await _transcriptController.close();
    if (!_errorController.isClosed) await _errorController.close();
  }
}
