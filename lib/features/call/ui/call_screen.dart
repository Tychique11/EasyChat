import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/enums/app_enums.dart';
import '../../../core/mock/sample_data.dart';
import '../../../models/app_user.dart';
import '../../../services/voice/voice_service.dart';
import '../../profile/initials.dart';
import '../call_service.dart';
import '../models/call_state.dart';
import '../webrtc_call_service.dart';

/// Écran d'appel traduit : STT → traduction → TTS, avec état partagé.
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
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Appel vocal'), centerTitle: true),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),

              CircleAvatar(
                radius: 55,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Text(
                  initialsFor(_peerName),
                  style: theme.textTheme.headlineMedium,
                ),
              ),

              const SizedBox(height: 20),

              Text(_peerName, style: theme.textTheme.headlineSmall),

              const SizedBox(height: 8),

              StreamBuilder<CallState>(
                stream: _callService.watchCall(widget.callId),
                initialData: _callService.currentState(widget.callId),
                builder: (context, snapshot) {
                  final state =
                      snapshot.data ??
                      CallState.idle(
                        widget.callId,
                        myLanguage: currentUser.preferredLang,
                      );

                  return Column(
                    children: [
                      Text(
                        '${state.myLanguage.displayName} ↔ '
                        '${state.remoteLanguage.displayName}',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _formattedDuration,
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        state.phase == CallPhase.ended
                            ? 'Appel terminé'
                            : 'Appel en cours',
                        style: theme.textTheme.bodySmall,
                      ),
                      const Spacer(),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.closed_caption),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Transcription en direct',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Moi : ${state.localText ?? 'La transcription apparaîtra ici...'}',
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Traduit (${state.remoteLanguage.displayName}) : '
                                '${state.remoteText ?? '—'}',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),

              const Spacer(),

              Wrap(
                alignment: WrapAlignment.spaceEvenly,
                spacing: 12,
                runSpacing: 12,
                children: [
                  _CallControl(
                    icon: _microphoneMuted ? Icons.mic_off : Icons.mic,
                    label: _microphoneMuted ? 'Activer' : 'Muet',
                    onPressed: () {
                      setState(() => _microphoneMuted = !_microphoneMuted);
                      unawaited(_webrtcService.setMuted(_microphoneMuted));
                    },
                  ),
                  if (_incomingPending)
                    _CallControl(
                      icon: Icons.call,
                      label: 'Décrocher',
                      backgroundColor: theme.colorScheme.primary,
                      foregroundColor: theme.colorScheme.onPrimary,
                      onPressed: _startingCall
                          ? null
                          : () => unawaited(_acceptIncomingCall()),
                    )
                  else
                    _CallControl(
                      icon: Icons.check_circle_outline,
                      label: _connected ? 'En ligne' : 'Appel en cours',
                      onPressed: null,
                    ),
                  if (_incomingPending)
                    _CallControl(
                      icon: Icons.call_end,
                      label: 'Refuser',
                      backgroundColor: theme.colorScheme.error,
                      foregroundColor: theme.colorScheme.onError,
                      onPressed: () => unawaited(_declineIncomingCall()),
                    ),
                  _CallControl(
                    icon: _speakerEnabled ? Icons.volume_up : Icons.volume_down,
                    label: 'Haut-parleur',
                    onPressed: () {
                      setState(() => _speakerEnabled = !_speakerEnabled);
                      unawaited(
                        _webrtcService.setSpeakerphone(_speakerEnabled),
                      );
                    },
                  ),
                  _CallControl(
                    icon: Icons.call_end,
                    label: 'Raccrocher',
                    backgroundColor: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                    onPressed: () => unawaited(_endCall()),
                  ),
                ],
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _CallControl extends StatelessWidget {
  const _CallControl({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.backgroundColor,
    this.foregroundColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filled(
          onPressed: onPressed,
          icon: Icon(icon),
          style: IconButton.styleFrom(
            backgroundColor: backgroundColor,
            foregroundColor: foregroundColor,
          ),
        ),
        const SizedBox(height: 6),
        Text(label),
      ],
    );
  }
}
