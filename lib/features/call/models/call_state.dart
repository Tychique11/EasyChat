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
    this.callingUserId,
    this.callingUserName,
    this.receivingUserId,
    this.receivingUserName,
    this.offer,
    this.answer,
    this.localText,
    this.remoteText,
    this.updatedAt,
  });

  final String callId;
  final CallPhase phase;
  final AppLanguage myLanguage;
  final AppLanguage remoteLanguage;

  final String? callingUserId;
  final String? callingUserName;
  final String? receivingUserId;
  final String? receivingUserName;
  final Map<String, dynamic>? offer;
  final Map<String, dynamic>? answer;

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
      callingUserId: readString(map['callingUserId']),
      callingUserName: readString(map['callingUserName']),
      receivingUserId: readString(map['receivingUserId']),
      receivingUserName: readString(map['receivingUserName']),
      offer: map['offer'] is Map
          ? Map<String, dynamic>.from(map['offer'] as Map)
          : null,
      answer: map['answer'] is Map
          ? Map<String, dynamic>.from(map['answer'] as Map)
          : null,
      localText: readString(map['localText']),
      remoteText: readString(map['remoteText']),
      updatedAt: readDate(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'phase': phase.code,
    'myLanguage': myLanguage.code,
    'remoteLanguage': remoteLanguage.code,
    'callingUserId': callingUserId,
    'callingUserName': callingUserName,
    'receivingUserId': receivingUserId,
    'receivingUserName': receivingUserName,
    'offer': offer,
    'answer': answer,
    'localText': localText,
    'remoteText': remoteText,
    'updatedAt': updatedAt == null ? null : Timestamp.fromDate(updatedAt!),
  };

  CallState copyWith({
    CallPhase? phase,
    AppLanguage? myLanguage,
    AppLanguage? remoteLanguage,
    String? callingUserId,
    String? callingUserName,
    String? receivingUserId,
    String? receivingUserName,
    Map<String, dynamic>? offer,
    Map<String, dynamic>? answer,
    String? localText,
    String? remoteText,
    DateTime? updatedAt,
  }) => CallState(
    callId: callId,
    phase: phase ?? this.phase,
    myLanguage: myLanguage ?? this.myLanguage,
    remoteLanguage: remoteLanguage ?? this.remoteLanguage,
    callingUserId: callingUserId ?? this.callingUserId,
    callingUserName: callingUserName ?? this.callingUserName,
    receivingUserId: receivingUserId ?? this.receivingUserId,
    receivingUserName: receivingUserName ?? this.receivingUserName,
    offer: offer ?? this.offer,
    answer: answer ?? this.answer,
    localText: localText ?? this.localText,
    remoteText: remoteText ?? this.remoteText,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}
