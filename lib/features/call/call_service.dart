import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/enums/app_enums.dart';
import '../../services/translation/translation_service.dart';

import 'models/call_state.dart';

/// Fonction de transcription branchée sur `VoiceService.listenAndTranscribe`.
typedef Transcribe = Future<String?> Function(AppLanguage language);

/// Appel traduit : état dans `calls/{callId}`, STT côté microphone et
/// traduction via [TranslationService].
///
/// En mode démo (Firebase indisponible), tout reste en mémoire : l'appel est
/// utilisable sur navigateur et desktop sans configuration supplémentaire.
class CallService {
  CallService({
    this._firestore,
    this.transcribe,
    this.translation,
    this.demo = false,
  });

  final FirebaseFirestore? _firestore;
  final Transcribe? transcribe;
  final TranslationService? translation;
  final bool demo;

  final Map<String, CallState> _demoCalls = <String, CallState>{};

  FirebaseFirestore get _store => _firestore ?? FirebaseFirestore.instance;

  String _path(String callId) => 'calls/$callId';

  CallState _localState(
    String callId, {
    AppLanguage myLanguage = AppLanguage.fr,
  }) => _demoCalls.putIfAbsent(
    callId,
    () => CallState.idle(callId, myLanguage: myLanguage),
  );

  /// Dernier état connu (mémoire locale), utilisé comme `initialData` de l'UI.
  CallState currentState(
    String callId, {
    AppLanguage myLanguage = AppLanguage.fr,
  }) => _localState(callId, myLanguage: myLanguage);

  /// Diffusion de l'état de l'appel.
  Stream<CallState> watchCall(String callId) async* {
    if (demo) {
      yield _localState(callId);
      yield* Stream<CallState>.periodic(
        const Duration(milliseconds: 400),
        (_) => _localState(callId),
      );
      return;
    }

    try {
      await for (final doc in _store.doc(_path(callId)).snapshots()) {
        yield doc.exists
            ? CallState.fromMap(doc.data()!, callId: callId)
            : _localState(callId);
      }
    } catch (_) {
      yield _localState(callId);
    }
  }

  /// Démarre (ou reprend) un appel avec la langue de l'utilisateur local.
  Future<void> startTranslatedCall({
    required String callId,
    required AppLanguage myLanguage,
    String? callingUserId,
    String? callingUserName,
    String? receivingUserId,
    String? receivingUserName,
  }) async {
    final state = CallState(
      callId: callId,
      phase: CallPhase.active,
      myLanguage: myLanguage,
      remoteLanguage: myLanguage.other,
      callingUserId: callingUserId,
      callingUserName: callingUserName,
      receivingUserId: receivingUserId,
      receivingUserName: receivingUserName,
      updatedAt: DateTime.now(),
    );

    _demoCalls[callId] = state;
    if (demo) {
      return;
    }

    try {
      await _store.doc(_path(callId)).set(state.toMap());
    } catch (_) {
      // Mode hors ligne : l'état local reste affiché.
    }
  }

  /// Transcrit ce que je dis, traduit vers la langue de mon interlocuteur et
  /// met à jour l'appel.
  Future<void> sendTranscription({
    required String callId,
    required String text,
    required AppLanguage language,
  }) async {
    final content = text.trim();
    if (content.isEmpty) {
      return;
    }

    final translated =
        await translation?.translate(
          content,
          from: language,
          to: language.other,
        ) ??
        content;

    final previous = _localState(callId, myLanguage: language);
    final state = previous.copyWith(
      phase: CallPhase.active,
      myLanguage: language,
      remoteLanguage: language.other,
      localText: content,
      remoteText: translated,
      updatedAt: DateTime.now(),
    );

    _demoCalls[callId] = state;
    if (demo) {
      return;
    }

    try {
      await _store.doc(_path(callId)).set(state.toMap());
    } catch (_) {
      // Mode hors ligne : l'état local reste affiché.
    }
  }

  /// Termine l'appel.
  Future<void> endCall(String callId) async {
    final previous = _localState(callId);
    final state = previous.copyWith(
      phase: CallPhase.ended,
      updatedAt: DateTime.now(),
    );

    _demoCalls[callId] = state;
    if (demo) {
      return;
    }

    try {
      await _store.doc(_path(callId)).set(state.toMap());
    } catch (_) {
      // Mode hors ligne : l'état local reste affiché.
    }
  }
}
