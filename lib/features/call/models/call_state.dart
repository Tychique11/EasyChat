import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;

import '../../../core/enums/app_enums.dart';
import '../../../models/model_helpers.dart';

/// Phases d'un appel traduit.
enum CallPhase { idle, initiating, active, ended }

extension CallPhaseX on CallPhase {
  String get code => switch (this) {
    CallPhase.idle => 'idle',
    CallPhase.initiating => 'initiating',
    CallPhase.active => 'active',
    CallPhase.ended => 'ended',
  };

  static CallPhase fromCode(String? code) => switch (code) {
    'initiating' => CallPhase.initiating,
    'active' => CallPhase.active,
    'ended' => CallPhase.ended,
    _ => CallPhase.idle,
  };
}

/// État partagé d'un appel `calls/{callId}` (Membre 6).
class CallState {
  const CallState({
    required this.callId,
    required this.phase,
    required this.myLanguage,
    required this.remoteLanguage,
    this.localText,
    this.remoteText,
    this.updatedAt,
  });

  final String callId;
  final CallPhase phase;
  final AppLanguage myLanguage;
  final AppLanguage remoteLanguage;

  /// Ce que j'ai dit (texte d'origine).
  final String? localText;

  /// La traduction affichée à mon interlocuteur.
  final String? remoteText;

  final DateTime? updatedAt;

  factory CallState.idle(
    String callId, {
    AppLanguage myLanguage = AppLanguage.fr,
  }) => CallState(
    callId: callId,
    phase: CallPhase.idle,
    myLanguage: myLanguage,
    remoteLanguage: myLanguage.other,
  );

  factory CallState.fromMap(
    Map<String, dynamic> map, {
    required String callId,
  }) {
    final myLanguage = AppLanguageX.fromCode(readString(map['myLanguage']));
    return CallState(
      callId: callId,
      phase: CallPhaseX.fromCode(readString(map['phase'])),
      myLanguage: myLanguage,
      remoteLanguage: AppLanguageX.fromCode(readString(map['remoteLanguage'])),
      localText: readString(map['localText']),
      remoteText: readString(map['remoteText']),
      updatedAt: readDate(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'phase': phase.code,
    'myLanguage': myLanguage.code,
    'remoteLanguage': remoteLanguage.code,
    'localText': localText,
    'remoteText': remoteText,
    'updatedAt': updatedAt == null ? null : Timestamp.fromDate(updatedAt!),
  };

  CallState copyWith({
    CallPhase? phase,
    AppLanguage? myLanguage,
    AppLanguage? remoteLanguage,
    String? localText,
    String? remoteText,
    DateTime? updatedAt,
  }) => CallState(
    callId: callId,
    phase: phase ?? this.phase,
    myLanguage: myLanguage ?? this.myLanguage,
    remoteLanguage: remoteLanguage ?? this.remoteLanguage,
    localText: localText ?? this.localText,
    remoteText: remoteText ?? this.remoteText,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}
