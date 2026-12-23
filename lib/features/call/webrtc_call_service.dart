import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Transport audio réel pour un appel EasyChat.
///
/// Protocole :
/// - l'appelant écrit une Offer dans `calls/{callId}` ;
/// - l'appelé regarde cette Offer, accepte et écrit une Answer ;
/// - les candidats ICE transitent dans `calls/{callId}/callerCandidates` ou
///   `calleeCandidates` avant la connexion WebRTC.
///
/// Les serveurs TURN sont fournis **hors du code** via `--dart-define` :
/// `TURN_URL` (une ou plusieurs URLs séparées par des virgules),
/// `TURN_USERNAME` et `TURN_CREDENTIAL`. Un service gratuit possible est
/// Metered TURN (offre gratuite) ou Cloudflare Calls ; les identifiants ne
/// doivent jamais être commités.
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
  bool _applyingRemoteAnswer = false;

  /// Notifié à chaque changement d'état de la connexion WebRTC.
  void Function(RTCPeerConnectionState state)? onConnectionState;

  /// État courant de la connexion WebRTC, ou `null` sans session.
  RTCPeerConnectionState? get connectionState => _peer?.connectionState;

  static const String _turnUrl = String.fromEnvironment('TURN_URL');
  static const String _turnUsername = String.fromEnvironment('TURN_USERNAME');
  static const String _turnCredential = String.fromEnvironment(
    'TURN_CREDENTIAL',
  );

  static const String _stunUrl1 = 'stun:stun.l.google.com:19302';
  static const String _stunUrl2 = 'stun:stun1.l.google.com:19302';

  /// Construit la liste ICE : STUN public + TURN si des identifiants
  /// d'environnement sont fournis. Aucun secret n'est présent dans le code.
  @visibleForTesting
  static List<Map<String, dynamic>> buildIceServers({
    String turnUrl = _turnUrl,
    String turnUsername = _turnUsername,
    String turnCredential = _turnCredential,
  }) {
    final servers = <Map<String, dynamic>>[
      <String, dynamic>{
        'urls': <String>[_stunUrl1, _stunUrl2],
      },
    ];
    final urls = turnUrl
        .split(',')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList(growable: false);
    if (urls.isNotEmpty &&
        turnUsername.trim().isNotEmpty &&
        turnCredential.trim().isNotEmpty) {
      for (final url in urls) {
        servers.add(<String, dynamic>{
          'urls': url,
          'username': turnUsername.trim(),
          'credential': turnCredential.trim(),
        });
      }
    }
    return servers;
  }

  final Map<String, dynamic> _iceServers = <String, dynamic>{
    'iceServers': buildIceServers(),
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
    final previous = _localStream;
    if (previous != null) {
      _localStream = null;
      await _stopStream(previous);
    }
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
    try {
      final stream = await getLocalStream();
      final peer = await createPeerConnection(_iceServers, _mediaConstraints);
      _peer = peer;
      peer.onConnectionState = (RTCPeerConnectionState state) {
        onConnectionState?.call(state);
      };
      for (final track in stream.getAudioTracks()) {
        await peer.addTrack(track, stream);
      }
    } catch (_) {
      await close();
      rethrow;
    }
  }

  Future<void> createOffer({required String callId}) async {
    if (_peer == null) {
      await init(caller: true);
    }
    final peer = _peer;
    if (peer == null) {
      throw StateError('La session WebRTC n’est pas initialisée');
    }

    peer.onIceCandidate = (RTCIceCandidate candidate) {
      if (_peer == null) return;
      unawaited(
        _addCandidate(
          _firestore
              .collection('calls')
              .doc(callId)
              .collection('callerCandidates'),
          candidate.toMap(),
        ),
      );
    };

    final offer = await peer.createOffer();
    await peer.setLocalDescription(offer);

    // On n'écrit plus `phase: initiating` ici : la phase a déjà été posée par
    // CallService.startTranslatedCall, et écrire `initiating` après coup
    // pourrait écraser une réponse déjà arrivée (`active`).
    await _firestore.collection('calls').doc(callId).set(<String, dynamic>{
      'offer': offer.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await _callSubscription?.cancel();
    _callSubscription = _firestore
        .collection('calls')
        .doc(callId)
        .snapshots()
        .listen((snapshot) {
          final data = snapshot.data();
          if (data == null) return;
          final activePeer = _peer;
          if (activePeer == null) return;

          if (data['phase'] == 'ended') {
            unawaited(close());
            return;
          }

          if (_applyingRemoteAnswer) return;
          final answer = _asDescription(data['answer']);
          if (answer != null &&
              activePeer.signalingState !=
                  RTCSignalingState.RTCSignalingStateStable) {
            _applyingRemoteAnswer = true;
            unawaited(() async {
              try {
                if (_peer == activePeer) {
                  await activePeer.setRemoteDescription(answer);
                }
              } catch (error) {
                debugPrint('[EasyChat] Answer WebRTC invalide : $error');
              } finally {
                _applyingRemoteAnswer = false;
              }
            }());
          }
        });

    await _calleeCandidatesSubscription?.cancel();
    _calleeCandidatesSubscription = _firestore
        .collection('calls')
        .doc(callId)
        .collection('calleeCandidates')
        .snapshots()
        .listen((snapshot) {
          final activePeer = _peer;
          if (activePeer == null) return;
          for (final change in snapshot.docChanges) {
            if (change.type != DocumentChangeType.added) continue;
            final candidate = _asCandidate(change.doc.data());
            if (candidate == null) continue;
            unawaited(_addIceCandidate(activePeer, candidate));
          }
        });
  }

  Future<void> acceptCall({required String callId}) async {
    await init(caller: false);
    try {
      final call = await _firestore.collection('calls').doc(callId).get();
      final data = call.data();
      final peer = _peer;
      if (peer == null) {
        throw StateError('La session WebRTC n’est pas initialisée');
      }
      final offer = _asDescription(data?['offer']);
      if (offer == null) {
        throw StateError('L’appel ne contient pas d’Offer valide');
      }

      await peer.setRemoteDescription(offer);

      peer.onIceCandidate = (RTCIceCandidate candidate) {
        if (_peer == null) return;
        unawaited(
          _addCandidate(
            _firestore
                .collection('calls')
                .doc(callId)
                .collection('calleeCandidates'),
            candidate.toMap(),
          ),
        );
      };

      final answer = await peer.createAnswer();
      await peer.setLocalDescription(answer);
      await _firestore.collection('calls').doc(callId).set(<String, dynamic>{
        'phase': 'active',
        'answer': answer.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await _callerCandidatesSubscription?.cancel();
      _callerCandidatesSubscription = _firestore
          .collection('calls')
          .doc(callId)
          .collection('callerCandidates')
          .snapshots()
          .listen((snapshot) {
            final activePeer = _peer;
            if (activePeer == null) return;
            for (final change in snapshot.docChanges) {
              if (change.type != DocumentChangeType.added) continue;
              final candidate = _asCandidate(change.doc.data());
              if (candidate == null) continue;
              unawaited(_addIceCandidate(activePeer, candidate));
            }
          });

      // Si la connexion est déjà établie (rare mais possible), le callback
      // onConnectionState a déjà été branché dans init().
      final state = peer.connectionState;
      if (state != null) onConnectionState?.call(state);
    } catch (_) {
      await close();
      rethrow;
    }
  }

  Future<void> declineCall({required String callId}) async {
    try {
      await _firestore.collection('calls').doc(callId).set(<String, dynamic>{
        'phase': 'ended',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } finally {
      await close();
    }
  }

  Future<void> endCall({required String callId}) async {
    try {
      await _firestore.collection('calls').doc(callId).set(<String, dynamic>{
        'phase': 'ended',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } finally {
      await close();
    }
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

  /// Libère **tout** : abonnements, pistes micro ([MediaStreamTrack.stop]) et
  /// connexion pair. Idempotent, sûr même si aucune session n'a démarré.
  Future<void> close() async {
    final callerSub = _callerCandidatesSubscription;
    final calleeSub = _calleeCandidatesSubscription;
    final callSub = _callSubscription;
    _callerCandidatesSubscription = null;
    _calleeCandidatesSubscription = null;
    _callSubscription = null;
    _applyingRemoteAnswer = false;

    await _safeCancel(callerSub);
    await _safeCancel(calleeSub);
    await _safeCancel(callSub);

    final peer = _peer;
    _peer = null;
    if (peer != null) {
      try {
        peer.onIceCandidate = null;
        peer.onConnectionState = null;
      } catch (_) {}
      try {
        await peer.close();
      } catch (error) {
        debugPrint('[EasyChat] Fermeture PeerConnection : $error');
      }
      try {
        await peer.dispose();
      } catch (_) {}
    }

    final stream = _localStream;
    _localStream = null;
    if (stream != null) {
      await _stopStream(stream);
    }
  }

  static Future<void> _stopStream(MediaStream stream) async {
    for (final track in stream.getTracks()) {
      try {
        await track.stop();
      } catch (error) {
        debugPrint('[EasyChat] Arrêt piste micro : $error');
      }
    }
    try {
      await stream.dispose();
    } catch (_) {}
  }

  static Future<void> _safeCancel(StreamSubscription<dynamic>? sub) async {
    if (sub == null) return;
    try {
      await sub.cancel();
    } catch (_) {}
  }

  static RTCSessionDescription? _asDescription(Object? value) {
    if (value is! Map) return null;
    final sdp = value['sdp'];
    final type = value['type'];
    if (sdp is! String || sdp.isEmpty) return null;
    if (type is! String || type.isEmpty) return null;
    return RTCSessionDescription(sdp, type);
  }

  static RTCIceCandidate? _asCandidate(Map<String, dynamic>? data) {
    if (data == null) return null;
    final candidate = data['candidate'];
    final sdpMid = data['sdpMid'];
    final sdpMLineIndex = data['sdpMLineIndex'];
    if (candidate is! String || candidate.isEmpty) return null;
    if (sdpMid != null && sdpMid is! String) return null;
    if (sdpMLineIndex != null && sdpMLineIndex is! int) return null;
    if (sdpMid == null && sdpMLineIndex == null) return null;
    return RTCIceCandidate(
      candidate,
      sdpMid as String?,
      sdpMLineIndex as int?,
    );
  }

  Future<void> _addCandidate(
    CollectionReference<Map<String, dynamic>> collection,
    Map<String, dynamic> candidate,
  ) async {
    try {
      await collection.add(candidate);
    } catch (error) {
      debugPrint('[EasyChat] Envoi candidat ICE : $error');
    }
  }

  Future<void> _addIceCandidate(
    RTCPeerConnection peer,
    RTCIceCandidate candidate,
  ) async {
    try {
      if (identical(_peer, peer)) {
        await peer.addCandidate(candidate);
      }
    } catch (error) {
      debugPrint('[EasyChat] Réception candidat ICE : $error');
    }
  }
}
