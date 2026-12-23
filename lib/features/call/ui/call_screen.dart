import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/mock/sample_data.dart';
import '../../../models/app_user.dart';
import '../../../services/voice/voice_service.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/easy_chat_chrome.dart';
import '../../profile/initials.dart';
import '../call_service.dart';
import '../models/call_state.dart';
import '../webrtc_call_service.dart';

/// Écran d'appel traduit fidèle aux maquettes HTML Appel (clair & sombre).
class CallScreen extends StatefulWidget {
  const CallScreen({
    super.key,
    this.callId = 'c1',
    this.viewer,
    this.peer,
    this.peerName,
    this.callService,
    this.voiceService,
    this.onEndCall,
    this.isCaller = true,
  });

  final String callId;
  final AppUser? viewer;
  final AppUser? peer;
  final String? peerName;
  final CallService? callService;
  final VoiceService? voiceService;
  final VoidCallback? onEndCall;
  final bool isCaller;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  Timer? _timer;
  int _seconds = 0;

  bool _microphoneMuted = false;
  bool _speakerEnabled = false;
  bool _translationEnabled = true;

  late final CallService _callService;
  late final VoiceService _voiceService;
  late final WebRTCCallService _webrtcService;
  bool _incomingPending = false;
  bool _connected = false;
  bool _startingCall = false;

  AppUser get currentUser => widget.viewer ?? SampleData.me;

  String get _peerName => widget.peerName ?? widget.peer?.name ?? 'John Carter';

  @override
  void initState() {
    super.initState();

    _callService = widget.callService ?? CallService();
    _voiceService = widget.voiceService ?? VoiceService();
    _webrtcService = WebRTCCallService();

    _incomingPending = !widget.isCaller;

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _seconds++);
      }
    });

    unawaited(_prepareCall());
    unawaited(_watchCallStatus());
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_webrtcService.close());
    super.dispose();
  }

  String get _formattedDuration {
    final minutes = (_seconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_seconds % 60).toString().padLeft(2, '0');

    return '$minutes:$seconds';
  }

  Future<void> _watchCallStatus() async {
    await for (final state in _callService.watchCall(widget.callId)) {
      if (!mounted) return;
      if (state.phase == CallPhase.active) {
        setState(() {
          _connected = true;
          _incomingPending = false;
        });
      } else if (state.phase == CallPhase.ended) {
        await _webrtcService.close();
        if (mounted && Navigator.canPop(context)) Navigator.pop(context);
        return;
      }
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
      if (!granted) {
        _snack('Autorisation du micro refusée.');
        return;
      }

      await _callService.startTranslatedCall(
        callId: widget.callId,
        myLanguage: currentUser.preferredLang,
        callingUserId: currentUser.id,
        callingUserName: currentUser.name,
        receivingUserId: widget.peer?.id,
        receivingUserName: _peerName,
      );
      await _webrtcService.createOffer(callId: widget.callId);
      if (mounted) {
        setState(() {
          _startingCall = false;
          _connected = false;
        });
      }
    } catch (_) {
      _snack('Impossible de démarrer l’appel.');
    } finally {
      if (mounted) setState(() => _startingCall = false);
    }
  }

  Future<void> _acceptIncomingCall() async {
    setState(() {
      _incomingPending = false;
      _startingCall = true;
    });

    try {
      final granted = await _voiceService.requestMicrophonePermission();
      if (!granted) {
        _snack('Autorisation du micro refusée.');
        await _webrtcService.declineCall(callId: widget.callId);
        return;
      }

      await _webrtcService.acceptCall(callId: widget.callId);
      if (mounted) {
        setState(() {
          _connected = true;
          _startingCall = false;
        });
      }
    } catch (_) {
      _snack('Impossible d’accepter l’appel.');
      await _webrtcService.declineCall(callId: widget.callId);
    } finally {
      if (mounted) setState(() => _startingCall = false);
    }
  }

  Future<void> _declineIncomingCall() async {
    await _webrtcService.declineCall(callId: widget.callId);
    await _callService.endCall(widget.callId);
    if (mounted && Navigator.canPop(context)) Navigator.pop(context);
  }

  void _snack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _endCall() async {
    await _callService.endCall(widget.callId);
    await _webrtcService.endCall(callId: widget.callId);
    try {
      await _voiceService.stopSpeaking();
    } catch (_) {
      // Silencieux : la fin d'appel ne doit jamais bloquer l'UI.
    }
    widget.onEndCall?.call();

    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return EasyChatHeaderSheet(
      header: Align(
        alignment: Alignment.centerLeft,
        child: EasyChatHeaderTitle(
          title: _incomingPending ? 'Appel entrant' : 'Appel en cours',
          showBack: true,
          onBack: () => Navigator.of(context).maybePop(),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          child: StreamBuilder<CallState>(
            stream: _callService.watchCall(widget.callId),
            initialData: _callService.currentState(widget.callId),
            builder: (context, snapshot) {
              final state =
                  snapshot.data ??
                  CallState.idle(
                    widget.callId,
                    myLanguage: currentUser.preferredLang,
                  );

              final status = state.phase == CallPhase.ended
                  ? 'Appel terminé'
                  : '$_formattedDuration · ${_translationEnabled ? 'traduction activée' : (_connected ? 'en ligne' : 'appel en cours')}';

              final subtitleText = state.remoteText?.isNotEmpty == true
                  ? state.remoteText!
                  : state.localText?.isNotEmpty == true
                  ? state.localText!
                  : 'La transcription apparaîtra ici...';

              return Column(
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
                    style: TextStyle(
                      fontSize: 15,
                      color: context.ecMuted,
                    ),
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
                            style: TextStyle(
                              fontSize: 13,
                              color: context.ecMuted,
                            ),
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
                                backgroundColor: AppColors.online,
                                foregroundColor: Colors.white,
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
                                onPressed: () =>
                                    unawaited(_declineIncomingCall()),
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
                                    _webrtcService.setSpeakerphone(
                                      _speakerEnabled,
                                    ),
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
                                onPressed: () => setState(
                                  () => _translationEnabled =
                                      !_translationEnabled,
                                ),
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
              );
            },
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
