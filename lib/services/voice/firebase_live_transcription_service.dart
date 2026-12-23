import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

/// Transcription en direct via Firebase AI Logic (Gemini Developer API).
///
/// Le même flux PCM 16 kHz mono est envoyé à cette session Live sous le type
/// MIME `audio/pcm;rate=16000`. La session renvoie de l'audio (et non du
/// texte) : seule la transcription d'entrée est utilisée pour le champ de
/// saisie.
class FirebaseLiveTranscriptionService {
  FirebaseLiveTranscriptionService({this.app});

  final FirebaseApp? app;
  LiveSession? _session;
  StreamSubscription<LiveServerResponse>? _receiveSubscription;

  final StreamController<String> _transcriptController =
      StreamController<String>.broadcast();
  final StreamController<Object?> _errorController =
      StreamController<Object?>.broadcast();
  final StreamController<void> _turnEndedController =
      StreamController<void>.broadcast();

  /// PCM reçu avant la fin de la connexion : conservé puis envoyé dès que la
  /// session est prête, pour ne pas perdre le début de la phrase.
  final List<Uint8List> _pendingPcm = <Uint8List>[];
  int _pendingPcmBytes = 0;
  Future<void> _sendQueue = Future<void>.value();

  String _accumulated = '';
  bool _connected = false;
  bool _acceptingInput = true;
  bool _buffering = true;

  Stream<String> get transcript => _transcriptController.stream;
  Stream<Object?> get errors => _errorController.stream;
  bool get isConnected => _connected;

  /// Modèle Live recommandé par Firebase AI Logic pour Google AI.
  static const String liveModel = 'gemini-4-live';

  /// Type MIME exact attendu par l'API Live pour le PCM 16 kHz.
  static const String inputAudioMimeType = 'audio/pcm;rate=16000';

  /// Plafond de sécurité pour le tampon pré-connexion (2 minutes de PCM).
  static const int maxBufferedPcmBytes = 4 * 1024 * 1024;

  /// Configuration Live : réponse audio (obligatoire pour la traduction
  /// audio) et transcription de l'entrée.
  @visibleForTesting
  static LiveGenerationConfig buildLiveConfig() => LiveGenerationConfig(
    responseModalities: const <ResponseModalities>[ResponseModalities.audio],
    inputAudioTranscription: AudioTranscriptionConfig(),
  );

  /// Transmet l'instruction système si elle est fournie, sinon ne l'envoie
  /// pas (pas de contenu vide).
  @visibleForTesting
  static Content? buildSystemInstruction(String? instruction) {
    final trimmed = instruction?.trim() ?? '';
    return trimmed.isEmpty ? null : Content.text(trimmed);
  }

  /// Ouvre une nouvelle session Live. Une session précédente est d'abord
  /// fermée proprement.
  Future<bool> connect({String? systemInstruction}) async {
    _accumulated = '';
    _acceptingInput = true;
    _buffering = true;
    _pendingPcm.clear();
    _pendingPcmBytes = 0;
    await _closeSession();

    try {
      final ai = FirebaseAI.googleAI(app: app);
      final model = ai.liveGenerativeModel(
        model: liveModel,
        liveGenerationConfig: buildLiveConfig(),
        systemInstruction: buildSystemInstruction(systemInstruction),
      );

      final session = await model.connect();
      if (!_acceptingInput) {
        // La session a été annulée (stop/déconnexion) pendant la connexion.
        await session.close();
        return false;
      }
      _session = session;
      _connected = true;

      _receiveSubscription = session.receive().listen(
        handleServerResponse,
        onError: (Object error, StackTrace stackTrace) {
          _connected = false;
          _emitError(error);
        },
        onDone: () {
          _connected = false;
          _completeTurn();
        },
        cancelOnError: false,
      );

      await _flushPendingPcm();
      return _connected;
    } catch (error) {
      _connected = false;
      _acceptingInput = false;
      _buffering = false;
      _pendingPcm.clear();
      _pendingPcmBytes = 0;
      _emitError(error);
      return false;
    }
  }

  /// Traite un message serveur. Exposé pour les tests unitaires sans réseau.
  void handleServerResponse(LiveServerResponse response) {
    handleServerMessage(response.message);
  }

  @visibleForTesting
  void handleServerMessage(LiveServerMessage message) {
    if (message is! LiveServerContent) return;
    final input = message.inputTranscription;
    final text = input?.text;
    if (text != null && text.isNotEmpty) {
      // La transcription Live arrive par fragments : on les accumule.
      _accumulated += text;
      if (!_transcriptController.isClosed) {
        _transcriptController.add(_accumulated);
      }
    }
    if ((input?.finished ?? false) || (message.turnComplete ?? false)) {
      _completeTurn();
    }
  }

  /// Envoie un morceau PCM. Tant que la connexion n'est pas terminée, le son
  /// est mis en mémoire puis rattrapé automatiquement par [connect].
  Future<void> sendPcm(Uint8List pcmChunk) async {
    if (pcmChunk.isEmpty || !_acceptingInput) return;
    if (_connected && !_buffering && _session != null) {
      await _enqueueSend(pcmChunk);
      return;
    }
    if (!_buffering && _connected) return;
    if (_pendingPcmBytes + pcmChunk.length > maxBufferedPcmBytes) return;
    final copy = Uint8List.fromList(pcmChunk);
    _pendingPcm.add(copy);
    _pendingPcmBytes += copy.length;
  }

  Future<void> _flushPendingPcm() async {
    while (_pendingPcm.isNotEmpty && _connected && _session != null) {
      final batch = List<Uint8List>.of(_pendingPcm);
      _pendingPcm.clear();
      _pendingPcmBytes = 0;
      for (final chunk in batch) {
        if (!_connected || _session == null) break;
        await _enqueueSend(chunk);
      }
    }
    _buffering = false;
  }

  Future<void> _enqueueSend(Uint8List pcmChunk) {
    final session = _session;
    if (session == null) return Future<void>.value();
    _sendQueue = _sendQueue.then((_) async {
      if (!_connected || _session == null) return;
      try {
        await session.sendAudioRealtime(
          InlineDataPart(inputAudioMimeType, pcmChunk),
        );
      } catch (error) {
        _connected = false;
        _emitError(error);
      }
    });
    return _sendQueue;
  }

  /// Attend les derniers mots (transcription d'entrée) avant de fermer la
  /// session. On laisse un court silence après le dernier fragment, sans
  /// dépasser [timeout].
  Future<void> finish({
    Duration timeout = const Duration(seconds: 4),
    Duration initialDelay = const Duration(milliseconds: 1200),
    Duration quietPeriod = const Duration(milliseconds: 500),
  }) async {
    _acceptingInput = false;
    if (!_connected || _session == null) return;
    await _sendQueue;

    final done = Completer<void>();
    Timer? quietTimer;
    Timer? maxTimer;
    Timer? initialTimer;
    StreamSubscription<String>? transcriptSub;
    StreamSubscription<void>? turnEndSub;

    void complete() {
      if (!done.isCompleted) done.complete();
    }

    void scheduleQuiet() {
      initialTimer?.cancel();
      quietTimer?.cancel();
      quietTimer = Timer(quietPeriod, complete);
    }

    transcriptSub = _transcriptController.stream.listen((_) => scheduleQuiet());
    turnEndSub = _turnEndedController.stream.listen((_) => scheduleQuiet());
    maxTimer = Timer(timeout, complete);
    initialTimer = Timer(initialDelay, complete);

    await done.future;
    await transcriptSub.cancel();
    await turnEndSub.cancel();
    quietTimer?.cancel();
    maxTimer.cancel();
    initialTimer.cancel();
  }

  void resetTranscript() {
    _accumulated = '';
  }

  Future<void> disconnect() async {
    _acceptingInput = false;
    _buffering = false;
    _pendingPcm.clear();
    _pendingPcmBytes = 0;
    await _closeSession();
    _completeTurn();
  }

  Future<void> dispose() async {
    await disconnect();
    if (!_transcriptController.isClosed) await _transcriptController.close();
    if (!_errorController.isClosed) await _errorController.close();
    if (!_turnEndedController.isClosed) await _turnEndedController.close();
  }

  @visibleForTesting
  int get pendingPcmBytesForTest => _pendingPcmBytes;

  @visibleForTesting
  int get pendingPcmChunksForTest => _pendingPcm.length;

  Future<void> _closeSession() async {
    _connected = false;
    _buffering = false;
    await _receiveSubscription?.cancel();
    _receiveSubscription = null;
    final session = _session;
    _session = null;
    if (session != null) {
      try {
        await session.close();
      } catch (_) {
        // La session est peut-être déjà fermée côté serveur.
      }
    }
  }

  void _completeTurn() {
    if (!_turnEndedController.isClosed) _turnEndedController.add(null);
  }

  void _emitError(Object error) {
    if (!_errorController.isClosed) _errorController.add(error);
  }
}
