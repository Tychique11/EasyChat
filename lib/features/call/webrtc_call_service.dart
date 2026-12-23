import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Transport audio réel pour un appel EasyChat.
///
/// Protocole :
/// - l'appelant écrit une Offer dans `calls/{callId}`;
/// - l'appelé regarde cette Offer, accepte et écrit une Answer;
/// - les candidats ICE transitent dans `calls/{callId}/callerCandidates` ou
///   `calledCandidates` avant la connexion WebRTC.
class WebRTCCallService {
  WebRTCCallService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  RTCPeerConnection? _peer;
  MediaStream? _localStream;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _callerCandidatesSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _calleeCandidatesSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _callSubscription;

  final Map<String, dynamic> _iceServers = <String, dynamic>{
    'iceServers': <Map<String, dynamic>>[
      <String, dynamic>{'urls': 'stun:stun.l.google.com:19302'},
      <String, dynamic>{'urls': 'stun:stun1.l.google.com:19302'},
    ],
  };

  final Map<String, dynamic> _mediaConstraints = <String, dynamic>{
    'mandatory': <String, dynamic>{
      'OfferToReceiveAudio': true,
      'OfferToReceiveVideo': false,
    },
    'optional': <Map<String, dynamic>>[
      <String, dynamic>{'DtlsSrtpKeyAgreement': true},
    ],
  };

  RTCPeerConnection get peerConnection {
    final peer = _peer;
    if (peer == null) {
      throw StateError('La session WebRTC n’est pas initialisée');
    }
    return peer;
  }

  Future<MediaStream> getLocalStream() async {
    final stream = await navigator.mediaDevices.getUserMedia(<String, dynamic>{
      'audio': <String, dynamic>{
        'echoCancellation': true,
        'noiseSuppression': true,
        'autoGainControl': true,
      },
      'video': false,
    });
    _localStream = stream;
    return stream;
  }

  Future<void> init({required bool caller}) async {
    await close();
    await getLocalStream();
    _peer = await createPeerConnection(_iceServers, _mediaConstraints);
    for (final track in _localStream!.getAudioTracks()) {
      await _peer!.addTrack(track, _localStream!);
    }
  }

  Future<void> createOffer({required String callId}) async {
    if (_peer == null) {
      await init(caller: true);
    }
    _peer!.onIceCandidate = (RTCIceCandidate candidate) {
      unawaited(
        _firestore
            .collection('calls')
            .doc(callId)
            .collection('callerCandidates')
            .add(candidate.toMap()),
      );
    };

    final offer = await _peer!.createOffer();
    await _peer!.setLocalDescription(offer);
    await _firestore.collection('calls').doc(callId).set(<String, dynamic>{
      'phase': 'initiating',
      'offer': offer.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    _callSubscription = _firestore
        .collection('calls')
        .doc(callId)
        .snapshots()
        .listen((snapshot) async {
          final data = snapshot.data();
          if (data == null) return;
          final answer = data['answer'];
          if (answer is Map &&
              _peer!.signalingState !=
                  RTCSignalingState.RTCSignalingStateStable) {
            await _peer!.setRemoteDescription(
              RTCSessionDescription(
                answer['sdp'] as String,
                answer['type'] as String,
              ),
            );
          }
          if (data['phase'] == 'ended') {
            await close();
          }
        });

    _calleeCandidatesSubscription = _firestore
        .collection('calls')
        .doc(callId)
        .collection('calleeCandidates')
        .snapshots()
        .listen((snapshot) {
          for (final change in snapshot.docChanges) {
            if (change.type != DocumentChangeType.added) continue;
            final data = change.doc.data();
            if (data == null) continue;
            unawaited(
              _peer!.addCandidate(
                RTCIceCandidate(
                  data['candidate'] as String?,
                  data['sdpMid'] as String?,
                  data['sdpMLineIndex'] as int?,
                ),
              ),
            );
          }
        });
  }

  Future<void> acceptCall({required String callId}) async {
    await init(caller: false);
    final call = await _firestore.collection('calls').doc(callId).get();
    final data = call.data();
    final offer = data?['offer'];
    if (offer is! Map) {
      throw StateError('L’appel ne contient pas d’Offer');
    }

    await _peer!.setRemoteDescription(
      RTCSessionDescription(offer['sdp'] as String, offer['type'] as String),
    );

    _peer!.onIceCandidate = (RTCIceCandidate candidate) {
      unawaited(
        _firestore
            .collection('calls')
            .doc(callId)
            .collection('calleeCandidates')
            .add(candidate.toMap()),
      );
    };

    final answer = await _peer!.createAnswer();
    await _peer!.setLocalDescription(answer);
    await _firestore.collection('calls').doc(callId).set(<String, dynamic>{
      'phase': 'active',
      'answer': answer.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    _callerCandidatesSubscription = _firestore
        .collection('calls')
        .doc(callId)
        .collection('callerCandidates')
        .snapshots()
        .listen((snapshot) {
          for (final change in snapshot.docChanges) {
            if (change.type != DocumentChangeType.added) continue;
            final data = change.doc.data();
            if (data == null) continue;
            unawaited(
              _peer?.addCandidate(
                RTCIceCandidate(
                  data['candidate'] as String?,
                  data['sdpMid'] as String?,
                  data['sdpMLineIndex'] as int?,
                ),
              ),
            );
          }
        });
  }

  Future<void> declineCall({required String callId}) async {
    await _firestore.collection('calls').doc(callId).set(<String, dynamic>{
      'phase': 'ended',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await close();
  }

  Future<void> endCall({required String callId}) async {
    await _firestore.collection('calls').doc(callId).set(<String, dynamic>{
      'phase': 'ended',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await close();
  }

  Future<void> setMuted(bool muted) async {
    final tracks = _localStream?.getAudioTracks() ?? const <MediaStreamTrack>[];
    for (final track in tracks) {
      track.enabled = !muted;
    }
  }

  Future<void> setSpeakerphone(bool enabled) async {
    await Helper.setSpeakerphoneOn(enabled);
  }

  Future<void> close() async {
    await _callerCandidatesSubscription?.cancel();
    await _calleeCandidatesSubscription?.cancel();
    await _callSubscription?.cancel();
    _callerCandidatesSubscription = null;
    _calleeCandidatesSubscription = null;
    _callSubscription = null;

    await _peer?.close();
    _peer = null;
    await _localStream?.dispose();
    _localStream = null;
  }
}
