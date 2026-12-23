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
///
/// Toutes les écritures Firestore sont partielles (`merge: true`) afin de ne
/// jamais effacer `offer`, `answer` ou les champs des candidats ICE écrits par
/// [WebRTCCallService].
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

  /// Appel entrant en cours (app ouverte). Permet d'afficher l'écran d'appel
  /// même si la notification FCM n'arrive pas.
  Stream<CallState?> watchIncomingCall(String userId) {
    final cleanId = userId.trim();
    if (demo || cleanId.isEmpty) return const Stream<CallState?>.empty();
    return _store
        .collection('calls')
        .where('receivingUserId', isEqualTo: cleanId)
        .where('phase', isEqualTo: CallPhase.initiating.code)
        .limit(1)
        .snapshots()
        .map((snapshot) {
          if (snapshot.docs.isEmpty) return null;
          final doc = snapshot.docs.first;
          return CallState.fromMap(doc.data(), callId: doc.id);
        });
  }

  /// Prépare l'appel : lit le profil des participants et passe en `initiating`.
  ///
  /// Ne passe **jamais** à `active` ici : seule la réponse du destinataire
  /// (`acceptCall`) active l'appel. L'écriture est fusionnée pour ne pas
  /// effacer une offer/answer déjà présente.
  Future<void> startTranslatedCall({
    required String callId,
    required AppLanguage myLanguage,
    String? callingUserId,
    String? callingUserName,
    String? receivingUserId,
    String? receivingUserName,
  }) async {
    final previous = _localState(callId, myLanguage: myLanguage);
    final state = CallState(
      callId: callId,
      phase: CallPhase.initiating,
      myLanguage: myLanguage,
      remoteLanguage: myLanguage.other,
      callingUserId: callingUserId ?? previous.callingUserId,
      callingUserName: callingUserName ?? previous.callingUserName,
      receivingUserId: receivingUserId ?? previous.receivingUserId,
      receivingUserName: receivingUserName ?? previous.receivingUserName,
      offer: previous.offer,
      answer: previous.answer,
      updatedAt: DateTime.now(),
    );

    _demoCalls[callId] = state;
    if (demo) {
      return;
    }

    try {
      await _store.doc(_path(callId)).set(<String, dynamic>{
        'phase': CallPhase.initiating.code,
        'myLanguage': state.myLanguage.code,
        'remoteLanguage': state.remoteLanguage.code,
        'callingUserId': state.callingUserId,
        'callingUserName': state.callingUserName,
        'receivingUserId': state.receivingUserId,
        'receivingUserName': state.receivingUserName,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      // Mode hors ligne : l'état local reste affiché.
    }
  }

  /// Passe l'appel en `active` (réponse du destinataire ou simulation démo).
  ///
  /// Retourne l'état actif. En mode démo, l'état local est mis à jour.
  Future<void> activateCall(
    String callId, {
    Map<String, dynamic>? answer,
  }) async {
    final previous = _localState(callId);
    final state = previous.copyWith(
      phase: CallPhase.active,
      answer: answer,
      updatedAt: DateTime.now(),
    );
    _demoCalls[callId] = state;
    if (demo) return;

    try {
      final payload = <String, dynamic>{
        'phase': CallPhase.active.code,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (answer != null) payload['answer'] = answer;
      await _store.doc(_path(callId)).set(payload, SetOptions(merge: true));
    } catch (_) {
      // Mode hors ligne : l'état local reste affiché.
    }
  }

  /// Transcrit ce que je dis, traduit vers la langue de mon interlocuteur et
  /// met à jour l'appel sans jamais écraser l'offer/answer ni la phase.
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
    if (previous.phase == CallPhase.ended) return;
    final state = previous.copyWith(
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
      await _store.doc(_path(callId)).set(<String, dynamic>{
        'myLanguage': state.myLanguage.code,
        'remoteLanguage': state.remoteLanguage.code,
        'localText': content,
        'remoteText': translated,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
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
      await _store.doc(_path(callId)).set(<String, dynamic>{
        'phase': CallPhase.ended.code,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      // Mode hors ligne : l'état local reste affiché.
    }
  }
}
