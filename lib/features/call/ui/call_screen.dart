import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../../core/enums/app_enums.dart';
import '../../../core/mock/sample_data.dart';
import '../../../models/app_user.dart';
import '../../../services/voice/voice_service.dart';
import '../../profile/initials.dart';
import '../call_service.dart';
import '../models/call_state.dart';

/// Écran d'appel traduit : STT → traduction → TTS, avec état partagé.
class CallScreen extends StatefulWidget {
  const CallScreen({
    super.key,
    this.callId = 'c1',
    this.viewer,
    this.peer,
    this.callService,
    this.voiceService,
    this.onEndCall,
  });

  final String callId;
  final AppUser? viewer;
  final AppUser? peer;
  final CallService? callService;
  final VoiceService? voiceService;
  final VoidCallback? onEndCall;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  Timer? _timer;
  int _seconds = 0;

  bool _microphoneMuted = false;
  bool _speakerEnabled = false;
  bool _busy = false;

  late final CallService _callService;
  late final VoiceService _voiceService;

  AppUser get currentUser => widget.viewer ?? SampleData.me;

  String get _peerName => widget.peer?.name ?? 'John Carter';

  @override
  void initState() {
    super.initState();

    _callService = widget.callService ?? CallService();
    _voiceService = widget.voiceService ?? VoiceService();

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _seconds++);
      }
    });

    unawaited(
      _callService.startTranslatedCall(
        callId: widget.callId,
        myLanguage: currentUser.preferredLang,
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _formattedDuration {
    final minutes = (_seconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_seconds % 60).toString().padLeft(2, '0');

    return '$minutes:$seconds';
  }

  void _snack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Future<void> _listenAndTranslate(AppLanguage language) async {
    if (_busy) {
      return;
    }
    if (kIsWeb) {
      _snack('Micro indisponible sur navigateur : utilise Android ou iOS.');
      return;
    }

    setState(() => _busy = true);
    try {
      final granted = await _voiceService.requestMicrophonePermission();
      if (!granted) {
        _snack('Autorisation du micro refusée.');
        return;
      }

      final text = await _voiceService.listenAndTranscribe(language);
      if (text == null || text.trim().isEmpty) {
        return;
      }

      await _callService.sendTranscription(
        callId: widget.callId,
        text: text,
        language: language,
      );

      // STT → traduction → TTS : on énonce la traduction destinée à l'autre.
      final state = _callService.currentState(widget.callId);
      final spoken = state.remoteText ?? state.localText ?? text;
      await _voiceService.speak(spoken, language: state.remoteLanguage);
    } catch (_) {
      _snack('Impossible de traiter la parole.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _endCall() async {
    await _callService.endCall(widget.callId);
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
                      Text(_formattedDuration, style: theme.textTheme.titleLarge),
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
                      setState(
                        () => _microphoneMuted = !_microphoneMuted,
                      );
                    },
                  ),
                  _CallControl(
                    icon: Icons.record_voice_over,
                    label: 'Parler',
                    onPressed: _microphoneMuted || _busy
                        ? null
                        : () => _listenAndTranslate(currentUser.preferredLang),
                  ),
                  _CallControl(
                    icon: _speakerEnabled ? Icons.volume_up : Icons.volume_down,
                    label: 'Haut-parleur',
                    onPressed: () {
                      setState(
                        () => _speakerEnabled = !_speakerEnabled,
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
