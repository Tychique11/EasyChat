import 'package:flutter/material.dart';

import '../../core/enums/app_enums.dart';
import '../../core/mock/sample_data.dart';
import '../../models/app_user.dart';
import 'feed_service.dart';

/// Écran de création d'une publication texte ou vocal.
class PostCreateScreen extends StatefulWidget {
  const PostCreateScreen({
    super.key,
    this.initialVoiceTranscript,
    this.onVoiceInput,
    this.viewer,
    required this.feedService,
  });

  final String? initialVoiceTranscript;
  final Future<String?> Function()? onVoiceInput;
  final AppUser? viewer;
  final FeedService feedService;

  @override
  State<PostCreateScreen> createState() => _PostCreateScreenState();
}

class _PostCreateScreenState extends State<PostCreateScreen> {
  late final TextEditingController _textController = TextEditingController(
    text: widget.initialVoiceTranscript ?? '',
  );
  late AppLanguage _language =
      widget.viewer?.preferredLang ?? SampleData.me.preferredLang;
  bool _voice = false;
  bool _publishing = false;
  String? _error;

  static const _maxLength = 500;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _startVoiceInput() async {
    final callback = widget.onVoiceInput;
    if (callback == null) {
      return;
    }
    final transcript = await callback();
    if (transcript == null || !mounted) {
      return;
    }
    setState(() {
      _voice = true;
      _textController.text = transcript;
      _textController.selection = TextSelection.collapsed(
        offset: transcript.length,
      );
    });
  }

  Future<void> _publish() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Écrivez quelque chose avant de publier.');
      return;
    }

    setState(() {
      _publishing = true;
      _error = null;
    });

    try {
      await widget.feedService.createPost(
        text: text,
        author: widget.viewer ?? SampleData.me,
        language: _language,
        voice: _voice,
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Publication impossible pour le moment.');
      }
    } finally {
      if (mounted) {
        setState(() => _publishing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final micEnabled = widget.onVoiceInput != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Nouveau post')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          children: [
            TextField(
              controller: _textController,
              maxLines: 6,
              maxLength: _maxLength,
              autocorrect: true,
              decoration: const InputDecoration(
                labelText: 'Votre message',
                hintText: 'Partagez quelque chose en français ou en anglais…',
                alignLabelWithHint: true,
              ),
              onChanged: (_) {
                if (_error != null) {
                  setState(() => _error = null);
                }
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.language_rounded, color: scheme.onSurfaceVariant),
                const SizedBox(width: 8),
                const Text('Langue d’origine :'),
                const Spacer(),
                DropdownButton<AppLanguage>(
                  value: _language,
                  onChanged: _publishing
                      ? null
                      : (value) => setState(() => _language = value!),
                  items: AppLanguage.values
                      .map(
                        (lang) => DropdownMenuItem(
                          value: lang,
                          child: Text(lang.displayName),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
            SwitchListTile(
              value: _voice,
              onChanged: _publishing
                  ? null
                  : (value) => setState(() => _voice = value),
              secondary: const Icon(Icons.record_voice_over_outlined),
              title: const Text('Publication vocale'),
              subtitle: const Text('Le texte sera lu avec la voix'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: micEnabled && !_publishing ? _startVoiceInput : null,
              icon: const Icon(Icons.mic_none_rounded),
              label: Text(
                micEnabled ? 'Dicter le message' : 'Micro indisponible',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: scheme.error)),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _publishing ? null : _publish,
              icon: _publishing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(_publishing ? 'Publication…' : 'Publier'),
            ),
          ],
        ),
      ),
    );
  }
}
