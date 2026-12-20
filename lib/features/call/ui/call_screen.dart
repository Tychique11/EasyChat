import 'dart:async';

import 'package:flutter/material.dart';

class CallScreen extends StatefulWidget {
  final VoidCallback? onEndCall;

  const CallScreen({super.key, this.onEndCall});

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  Timer? _timer;
  int _seconds = 0;

  bool _microphoneMuted = false;
  bool _speakerEnabled = false;

  final String _transcription = 'La transcription apparaîtra ici...';

  @override
  void initState() {
    super.initState();

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _seconds++);
      }
    });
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

  void _endCall() {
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
                child: Text('JC', style: theme.textTheme.headlineMedium),
              ),

              const SizedBox(height: 20),

              Text('John Carter', style: theme.textTheme.headlineSmall),

              const SizedBox(height: 8),

              Text('Français ↔ English', style: theme.textTheme.bodyMedium),

              const SizedBox(height: 16),

              Text(_formattedDuration, style: theme.textTheme.titleLarge),

              const Spacer(),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.closed_caption),
                          SizedBox(width: 8),
                          Text(
                            'Transcription en direct',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(_transcription),
                    ],
                  ),
                ),
              ),

              const Spacer(),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _CallControl(
                    icon: _microphoneMuted ? Icons.mic_off : Icons.mic,
                    label: _microphoneMuted ? 'Activer' : 'Muet',
                    onPressed: () {
                      setState(() {
                        _microphoneMuted = !_microphoneMuted;
                      });
                    },
                  ),
                  _CallControl(
                    icon: _speakerEnabled ? Icons.volume_up : Icons.volume_down,
                    label: 'Haut-parleur',
                    onPressed: () {
                      setState(() {
                        _speakerEnabled = !_speakerEnabled;
                      });
                    },
                  ),
                  _CallControl(
                    icon: Icons.call_end,
                    label: 'Raccrocher',
                    backgroundColor: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                    onPressed: _endCall,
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
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const _CallControl({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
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
