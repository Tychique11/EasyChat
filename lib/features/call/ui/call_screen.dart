import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../../core/mock/sample_data.dart';
import '../../../models/app_user.dart';
import '../../../services/voice/firebase_live_transcription_service.dart';
import '../../../services/voice/local_audio_recorder.dart';
import '../../../services/notifications/push_notification_service.dart';
import '../../../services/voice/voice_service.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/easy_chat_chrome.dart';
import '../../profile/initials.dart';
import '../call_service.dart';
import '../call_tones.dart';
import '../call_transcription_session.dart';
import '../models/call_state.dart';
import '../webrtc_call_service.dart';

/// Écran d'appel traduit fidèle aux maquettes HTML Appel (clair & sombre).
class CallScreen extends StatefulWidget {
  const CallScreen({
    super.key,
    this.callId = 'c1',
    this.viewer,
    this.peer,
    this.peerId,
    this.peerName,
    this.callService,
    this.voiceService,
    this.notifications,
    this.onEndCall,
    this.isCaller = true,
    this.tonePlayer,
    this.webrtcService,
    this.recorderFactory,
    this.liveFactory,
  });

  final String callId;
  final AppUser? viewer;
  final AppUser? peer;
  final String? peerId;
  final String? peerName;
  final CallService? callService;
  final VoiceService? voiceService;
  final PushNotificationService? notifications;
  final VoidCallback? onEndCall;
  final bool isCaller;

  /// Injectables pour les tests ; `null` = implémentations réelles.
  final CallTonePlayer? tonePlayer;
  final WebRTCCallService? webrtcService;
  final LocalAudioRecorder Function()? recorderFactory;
  final FirebaseLiveTranscriptionService Function()? liveFactory;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  static const Duration _ringTimeoutDuration = Duration(seconds: 40);

  Timer? _durationTimer;
  Timer? _ringTimeout;
  Timer? _demoAnswerTimer;
  int _seconds = 0;
  bool _timerStarted = false;

  StreamSubscription<CallState>? _callSubscription;
  CallState? _callState;
  CallTranscriptionSession? _transcription;

  bool _microphoneMuted = false;
  bool _speakerEnabled = false;
  bool _translationEnabled = true;

  late final CallService _callService;
  late final VoiceService _voiceService;
  late final WebRTCCallService _webrtcService;
  late final CallTonePlayer _tones;

  bool _incomingPending = false;
  bool _serviceActive = false;
  bool _connectionReady = false;
  bool _ringing = false;
  bool _startingCall = false;
  bool _ending = false;

  AppUser get currentUser => widget.viewer ?? SampleData.me;

  String get _peerName => widget.peerName ?? widget.peer?.name ?? 'John Carter';

  bool get _isConnected => _serviceActive && _connectionReady;

  @override
  void initState() {
    super.initState();

    _callService = widget.callService ?? CallService();
    _voiceService = widget.voiceService ?? VoiceService();
    _webrtcService = widget.webrtcService ?? WebRTCCallService();
    _tones = widget.tonePlayer ?? SynthCallTonePlayer();
    _webrtcService.onConnectionState = _onWebrtcConnectionState;

    _incomingPending = !widget.isCaller;
    _callState = _callService.currentState(
      widget.callId,
      myLanguage: currentUser.preferredLang,
    );

    _callSubscription = _callService
        .watchCall(widget.callId)
        .listen(_onCallState, onError: (Object _) {});

    if (!widget.isCaller) {
      _ringing = true;
      _startIncomingToneAndTimeout();
    }

    unawaited(_prepareCall());
  }

  @override
  void dispose() {
    _callSubscription?.cancel();
    _callSubscription = null;
    _durationTimer?.cancel();
    _durationTimer = null;
    _ringTimeout?.cancel();
    _ringTimeout = null;
    _demoAnswerTimer?.cancel();
    _demoAnswerTimer = null;

    unawaited(_stopTranscription());
    unawaited(_tones.dispose());
    unawaited(_webrtcService.close());
    unawaited(_voiceService.stopSpeaking());
    if (!_ending) {
      _ending = true;
      unawaited(_callService.endCall(widget.callId));
    }
    super.dispose();
  }

  String get _formattedDuration {
    final minutes = (_seconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_seconds % 60).toString().padLeft(2, '0');

    return '$minutes:$seconds';
  }

  void _onCallState(CallState state) {
    if (!mounted || _ending) return;
    _callState = state;

    if (state.phase == CallPhase.active) {
      final wasActive = _serviceActive;
      _serviceActive = true;
      _incomingPending = false;
      if (!wasActive) {
        _onAnswered();
      } else if (_isConnected) {
        _maybeStartConnected();
      }
      if (mounted) setState(() {});
      return;
    }

    if (state.phase == CallPhase.ended) {
      if (!_ending) {
        _ending = true;
        unawaited(_handleRemoteEnded());
      }
      return;
    }

    if (state.phase == CallPhase.initiating && !widget.isCaller) {
      _ringing = true;
    }
    if (mounted) setState(() {});
  }

  void _onWebrtcConnectionState(RTCPeerConnectionState state) {
    if (!mounted || _ending) return;
    if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
      final newlyConnected = !_connectionReady;
      _connectionReady = true;
      if (newlyConnected && widget.notifications != null) {
        unawaited(widget.notifications!.markCallConnected(widget.callId));
      }
      _maybeStartConnected();
      if (mounted) setState(() {});
    } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
      _snack('Connexion audio impossible.');
      unawaited(_terminateCall());
    }
  }

  void _onAnswered() {
    _ringing = false;
    _incomingPending = false;
    _stopTones();
    _ringTimeout?.cancel();
    _ringTimeout = null;
    _maybeStartConnected();
  }

  void _maybeStartConnected() {
    if (_timerStarted || !_isConnected || _ending) return;
    _timerStarted = true;
    _seconds = 0;
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _seconds++);
    });
    if (_translationEnabled) {
      unawaited(_startTranscription());
    }
  }

  Future<void> _prepareCall() async {
    if (!widget.isCaller) {
      setState(() => _incomingPending = true);
      return;
    }
    await _startOutgoingCall();
  }

  Future<void> _startOutgoingCall() async {
    if (_startingCall) return;
    setState(() => _startingCall = true);

    try {
      final granted = await _voiceService.requestMicrophonePermission();
      if (!mounted) return;
      if (!granted) {
        await _failStart('Autorisation du micro refusée.');
        return;
      }

      await _callService.startTranslatedCall(
        callId: widget.callId,
        myLanguage: currentUser.preferredLang,
        callingUserId: currentUser.id,
        callingUserName: currentUser.name,
        receivingUserId: widget.peerId ?? widget.peer?.id,
        receivingUserName: _peerName,
      );
      if (!mounted) return;

      if (_callService.demo) {
        // Mode démo : aucun signalement WebRTC ni Firestore, on simule la
        // réponse après une courte sonnerie.
        setState(() {
          _ringing = true;
          _startingCall = false;
        });
        _startOutgoingToneAndTimeout();
        _demoAnswerTimer = Timer(const Duration(milliseconds: 1500), () {
          _demoAnswerTimer = null;
          if (!mounted || _ending) return;
          unawaited(_demoAnswer());
        });
        return;
      }

      await _webrtcService.createOffer(callId: widget.callId);
      final notifications = widget.notifications;
      if (notifications != null) {
        unawaited(notifications.notifyCallStarted(callId: widget.callId));
      }
      if (!mounted) return;
      setState(() {
        _ringing = true;
        _startingCall = false;
      });
      _startOutgoingToneAndTimeout();
    } catch (_) {
      if (mounted) await _failStart('Impossible de démarrer l’appel.');
    } finally {
      if (mounted && _startingCall) {
        setState(() => _startingCall = false);
      }
    }
  }

  Future<void> _demoAnswer() async {
    await _callService.activateCall(widget.callId);
    if (!mounted || _ending) return;
    _serviceActive = true;
    _connectionReady = true;
    _onAnswered();
    if (mounted) setState(() {});
  }

  void _startOutgoingToneAndTimeout() {
    if (_ending) return;
    unawaited(_tones.startRingback());
    _armRingTimeout();
  }

  void _startIncomingToneAndTimeout() {
    if (_ending) return;
    unawaited(_tones.startRingtone());
    _armRingTimeout();
  }

  void _armRingTimeout() {
    _ringTimeout?.cancel();
    _ringTimeout = Timer(_ringTimeoutDuration, () {
      _ringTimeout = null;
      if (!mounted || _ending || _isConnected) return;
      final missed = _incomingPending || !widget.isCaller;
      _snack(missed ? 'Appel manqué.' : 'Pas de réponse.');
      unawaited(_terminateCall(decline: missed));
    });
  }

  Future<void> _acceptIncomingCall() async {
    if (_startingCall || _ending) return;
    setState(() {
      _incomingPending = false;
      _ringing = false;
      _startingCall = true;
    });
    _stopTones();
    _ringTimeout?.cancel();
    _ringTimeout = null;

    try {
      final granted = await _voiceService.requestMicrophonePermission();
      if (!mounted) return;
      if (!granted) {
        _snack('Autorisation du micro refusée.');
        await _terminateCall(decline: true);
        return;
      }

      if (_callService.demo) {
        await _callService.activateCall(widget.callId);
        if (!mounted || _ending) return;
        _serviceActive = true;
        _connectionReady = true;
        if (mounted) setState(() => _startingCall = false);
        _onAnswered();
        if (mounted) setState(() {});
        return;
      }

      await _webrtcService.acceptCall(callId: widget.callId);
      if (!mounted) return;
      _serviceActive = true;
      _connectionReady =
          _webrtcService.connectionState ==
          RTCPeerConnectionState.RTCPeerConnectionStateConnected;
      if (mounted) setState(() => _startingCall = false);
      _onAnswered();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        _snack('Impossible d’accepter l’appel.');
        await _terminateCall(decline: true);
      }
    } finally {
      if (mounted && _startingCall) {
        setState(() => _startingCall = false);
      }
    }
  }

  Future<void> _declineIncomingCall() => _terminateCall(decline: true);

  Future<void> _endCall() => _terminateCall();

  Future<void> _failStart(String message) async {
    _snack(message);
    await _terminateCall();
  }

  /// Arrête tout (micro, tonalités, transcription, pendules), signale la fin
  /// de l'appel au service et ferme l'écran.
  Future<void> _terminateCall({bool decline = false}) async {
    if (_ending) return;
    _ending = true;

    _ringTimeout?.cancel();
    _ringTimeout = null;
    _demoAnswerTimer?.cancel();
    _demoAnswerTimer = null;
    _durationTimer?.cancel();
    _durationTimer = null;
    final callSub = _callSubscription;
    _callSubscription = null;
    await _cancelSub(callSub);

    await _stopTranscription();
    await _tones.dispose();
    await _stopSpeakingSafely();

    if (decline) {
      try {
        await _callService.endCall(widget.callId);
      } catch (_) {}
      if (_callService.demo) {
        await _webrtcService.close();
      } else {
        try {
          await _webrtcService.declineCall(callId: widget.callId);
        } catch (_) {
          await _webrtcService.close();
        }
      }
    } else {
      try {
        await _callService.endCall(widget.callId);
      } catch (_) {}
      if (_callService.demo) {
        await _webrtcService.close();
      } else {
        try {
          await _webrtcService.endCall(callId: widget.callId);
        } catch (_) {
          await _webrtcService.close();
        }
      }
    }

    _popIfPossible();
  }

  Future<void> _handleRemoteEnded() async {
    _ringTimeout?.cancel();
    _ringTimeout = null;
    _demoAnswerTimer?.cancel();
    _demoAnswerTimer = null;
    _durationTimer?.cancel();
    _durationTimer = null;
    final callSub = _callSubscription;
    _callSubscription = null;
    await _cancelSub(callSub);
    await _stopTranscription();
    await _tones.dispose();
    await _stopSpeakingSafely();
    await _webrtcService.close();
    _popIfPossible();
  }

  void _stopTones() {
    unawaited(_tones.stop());
  }

  Future<void> _stopSpeakingSafely() async {
    try {
      await _voiceService.stopSpeaking();
    } catch (_) {}
  }

  Future<void> _startTranscription() async {
    if (!_translationEnabled || !_isConnected || _ending) return;
    await _stopTranscription();
    if (!mounted || !_translationEnabled || !_isConnected || _ending) return;

    final session = CallTranscriptionSession(
      callId: widget.callId,
      language: currentUser.preferredLang,
      callService: _callService,
      recorderFactory: widget.recorderFactory,
      liveFactory: widget.liveFactory,
      onError: (message) {
        debugPrint('[EasyChat] Appel transcription : $message');
      },
    );
    _transcription = session;
    final started = await session.start();
    if (!started) {
      if (identical(_transcription, session)) {
        _transcription = null;
      }
      await session.stop();
      if (mounted && _translationEnabled && _isConnected && !_ending) {
        _snack('Transcription indisponible.');
      }
      return;
    }
    if (!identical(_transcription, session) ||
        !_translationEnabled ||
        !_isConnected ||
        _ending) {
      await session.stop();
    }
  }

  Future<void> _stopTranscription() async {
    final session = _transcription;
    _transcription = null;
    if (session != null) {
      try {
        await session.stop();
      } catch (_) {}
    }
    await _stopSpeakingSafely();
  }

  Future<void> _toggleTranslation() async {
    final enabled = !_translationEnabled;
    setState(() => _translationEnabled = enabled);
    if (!enabled) {
      await _stopTranscription();
    } else if (_isConnected) {
      unawaited(_startTranscription());
    }
  }

  static Future<void> _cancelSub(StreamSubscription<dynamic>? sub) async {
    if (sub == null) return;
    try {
      await sub.cancel();
    } catch (_) {}
  }

  void _popIfPossible() {
    if (!mounted) return;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final state =
        _callState ??
        _callService.currentState(
          widget.callId,
          myLanguage: currentUser.preferredLang,
        );

    final String status;
    if (state.phase == CallPhase.ended) {
      status = 'Appel terminé';
    } else if (_isConnected) {
      status =
          '$_formattedDuration · ${_translationEnabled ? 'traduction activée' : 'en ligne'}';
    } else if (_ringing || _incomingPending) {
      status = 'Ça sonne…';
    } else {
      status = 'Appel en cours…';
    }

    final subtitleText = state.remoteText?.isNotEmpty == true
        ? state.remoteText!
        : state.localText?.isNotEmpty == true
        ? state.localText!
        : 'La transcription apparaîtra ici...';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _ending) return;
        unawaited(_terminateCall(decline: _incomingPending && !widget.isCaller));
      },
      child: EasyChatHeaderSheet(
        header: Align(
          alignment: Alignment.centerLeft,
          child: EasyChatHeaderTitle(
            title: _incomingPending ? 'Appel entrant' : 'Appel en cours',
            showBack: true,
            onBack: () => unawaited(
              _terminateCall(decline: _incomingPending && !widget.isCaller),
            ),
          ),
        ),
        child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          child: Column(
            children: [
              const SizedBox(height: 12),
              EasyChatAvatar(
                label: initialsFor(_peerName),
                size: 112,
                fontSize: 32,
                photoUrl: widget.peer?.photoUrl,
              ),
              const SizedBox(height: 10),
              Text(
                _peerName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: context.ecText,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                status,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: context.ecMuted),
              ),
              const SizedBox(height: 24),
              EasyChatCard(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sous-titres',
                        style: TextStyle(fontSize: 13, color: context.ecMuted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitleText,
                        style: TextStyle(
                          fontSize: 15,
                          color: context.ecText,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _incomingPending
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _CircleCallButton(
                            icon: Icons.call_rounded,
                            label: 'Décrocher',
                            backgroundColor: context.ecPrimary,
                            foregroundColor: context.ecOnPrimary,
                            bordered: false,
                            onPressed: _startingCall
                                ? null
                                : () => unawaited(_acceptIncomingCall()),
                          ),
                          _CircleCallButton(
                            icon: Icons.call_end_rounded,
                            label: 'Refuser',
                            backgroundColor: AppColors.hangUp,
                            foregroundColor: Colors.white,
                            bordered: false,
                            onPressed: () => unawaited(_declineIncomingCall()),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _CircleCallButton(
                            icon: _microphoneMuted
                                ? Icons.mic_off_outlined
                                : Icons.mic_none_rounded,
                            label: _microphoneMuted
                                ? 'Activer le micro'
                                : 'Couper le micro',
                            backgroundColor: _microphoneMuted
                                ? context.ecPrimary
                                : context.ecSurface,
                            foregroundColor: _microphoneMuted
                                ? context.ecOnPrimary
                                : context.ecText,
                            bordered: !_microphoneMuted,
                            onPressed: () {
                              setState(
                                () => _microphoneMuted = !_microphoneMuted,
                              );
                              unawaited(
                                _webrtcService.setMuted(_microphoneMuted),
                              );
                            },
                          ),
                          _CircleCallButton(
                            icon: _speakerEnabled
                                ? Icons.volume_up_outlined
                                : Icons.volume_down_outlined,
                            label: 'Haut-parleur',
                            backgroundColor: _speakerEnabled
                                ? context.ecPrimary
                                : context.ecSurface,
                            foregroundColor: _speakerEnabled
                                ? context.ecOnPrimary
                                : context.ecText,
                            bordered: !_speakerEnabled,
                            onPressed: () {
                              setState(
                                () => _speakerEnabled = !_speakerEnabled,
                              );
                              unawaited(
                                _webrtcService.setSpeakerphone(_speakerEnabled),
                              );
                            },
                          ),
                          _CircleCallButton(
                            icon: Icons.translate_rounded,
                            label: 'Traduction',
                            backgroundColor: _translationEnabled
                                ? context.ecPrimary
                                : context.ecSurface,
                            foregroundColor: _translationEnabled
                                ? context.ecOnPrimary
                                : context.ecText,
                            bordered: !_translationEnabled,
                            onPressed: () => unawaited(_toggleTranslation()),
                          ),
                          _CircleCallButton(
                            icon: Icons.call_end_rounded,
                            label: 'Raccrocher',
                            backgroundColor: AppColors.hangUp,
                            foregroundColor: Colors.white,
                            bordered: false,
                            onPressed: () => unawaited(_endCall()),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _CircleCallButton extends StatelessWidget {
  const _CircleCallButton({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.bordered,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final bool bordered;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: Material(
          color: backgroundColor,
          shape: CircleBorder(
            side: bordered
                ? BorderSide(color: context.ecBorder)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              width: 64,
              height: 64,
              child: Icon(icon, size: 24, color: foregroundColor),
            ),
          ),
        ),
      ),
    );
  }
}
