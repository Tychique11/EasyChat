import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/app_user.dart';
import '../../models/model_helpers.dart';
import 'models/call_state.dart';

/// Entrée réelle de l'historique des appels (issue de `calls/{callId}`).
class CallHistoryEntry {
  const CallHistoryEntry({
    required this.callId,
    required this.peerId,
    required this.peerName,
    required this.isOutgoing,
    required this.isMissed,
    required this.at,
    required this.phase,
  });

  final String callId;
  final String peerId;
  final String peerName;
  final bool isOutgoing;
  final bool isMissed;
  final DateTime? at;
  final CallPhase phase;

  /// Construit une entrée pour [viewerId], ou `null` si le document n'appartient
  /// pas à cette personne / ne contient pas les participants.
  static CallHistoryEntry? tryFromMap(
    String callId,
    Map<String, dynamic> data,
    String viewerId,
  ) {
    final callingId = readString(data['callingUserId']);
    final receivingId = readString(data['receivingUserId']);
    if (callingId == null ||
        receivingId == null ||
        (callingId != viewerId && receivingId != viewerId)) {
      return null;
    }
    final outgoing = callingId == viewerId;
    final peerId = outgoing ? receivingId : callingId;
    final peerName =
        readString(
          outgoing ? data['receivingUserName'] : data['callingUserName'],
        ) ??
        'Utilisateur';
    final phase = CallPhaseX.fromCode(readString(data['phase']));
    final answered = data['answer'] is Map;
    final isMissed = !outgoing && phase == CallPhase.ended && !answered;
    return CallHistoryEntry(
      callId: callId,
      peerId: peerId,
      peerName: peerName,
      isOutgoing: outgoing,
      isMissed: isMissed,
      at: readDate(data['updatedAt']) ?? readDate(data['createdAt']),
      phase: phase,
    );
  }
}

/// Flux temps réel des appels impliquant l'utilisateur (`calls` Firestore).
class CallHistoryService {
  CallHistoryService({this.firestore, this.demo = false});

  final FirebaseFirestore? firestore;
  final bool demo;

  FirebaseFirestore get _store => firestore ?? FirebaseFirestore.instance;

  Stream<List<CallHistoryEntry>> watchHistory(AppUser viewer) {
    if (demo) {
      return Stream<List<CallHistoryEntry>>.value(
        const <CallHistoryEntry>[],
      );
    }

    late StreamController<List<CallHistoryEntry>> controller;
    final byCallId = <String, Map<String, dynamic>>{};
    final subscriptions =
        <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];

    void emit() {
      if (controller.isClosed) return;
      final entries = <CallHistoryEntry>[];
      for (final entry in byCallId.entries) {
        final parsed = CallHistoryEntry.tryFromMap(
          entry.key,
          entry.value,
          viewer.id,
        );
        if (parsed != null) entries.add(parsed);
      }
      entries.sort((a, b) {
        final aAt = a.at ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bAt = b.at ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bAt.compareTo(aAt);
      });
      controller.add(entries);
    }

    void listenQuery(Query<Map<String, dynamic>> query) {
      subscriptions.add(
        query.snapshots().listen(
          (snapshot) {
            for (final change in snapshot.docChanges) {
              if (change.type == DocumentChangeType.removed) {
                byCallId.remove(change.doc.id);
              } else {
                final data = change.doc.data();
                if (data != null) {
                  byCallId[change.doc.id] = data;
                }
              }
            }
            emit();
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!controller.isClosed) {
              controller.addError(error, stackTrace);
            }
          },
        ),
      );
    }

    controller = StreamController<List<CallHistoryEntry>>(
      onListen: () {
        listenQuery(
          _store.collection('calls').where(
            'callingUserId',
            isEqualTo: viewer.id,
          ),
        );
        listenQuery(
          _store.collection('calls').where(
            'receivingUserId',
            isEqualTo: viewer.id,
          ),
        );
      },
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        subscriptions.clear();
      },
    );
    return controller.stream;
  }
}
