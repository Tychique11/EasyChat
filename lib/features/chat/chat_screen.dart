import 'dart:async';

import 'package:flutter/material.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:easy_chat/services/translation/translation_service.dart';
import 'package:easy_chat/services/voice/voice_service.dart';
import 'package:easy_chat/services/voice/local_audio_recorder.dart';
import 'package:easy_chat/services/voice/firebase_live_transcription_service.dart';
import 'chat_service.dart';

class ChatScreen extends StatefulWidget {
  final String conversationId;
  final AppUser? viewer;
  final Future<String?> Function()? onVoiceInput;
  final Future<void> Function(String text, AppLanguage lang)? onSpeak;
  final ChatService? chatService;
  final TranslationService? translation;
  final VoiceService? voiceService;
  final String? peerId;
  final String? peerName;

  const ChatScreen({
    super.key,
    this.conversationId = 'c1',
    this.viewer,
    this.onVoiceInput,
    this.onSpeak,
    this.chatService,
    this.translation,
    this.voiceService,
    this.peerId,
    this.peerName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final ChatService _chatService;
  TranslationService? _translation;
  VoiceService? _voice;

  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  /// Traductions calculées à la demande, indexées par message + langue cible.
  final Map<String, String> _translationCache = <String, String>{};
  final List<ChatMessage> _olderMessages = <ChatMessage>[];
  bool _loadingOlder = false;
  bool _noMoreOlder = false;
  final Set<String> _expandedTranslations = <String>{};
  final Set<String> _expandedTranscripts = <String>{};
  final Set<String> _pendingTranslations = <String>{};

  bool _starting = false;
  Offset? _pressOrigin;
  final LocalAudioRecorder _localAudioRecorder = LocalAudioRecorder();
  final FirebaseLiveTranscriptionService _liveTranscription =
      FirebaseLiveTranscriptionService();
  StreamSubscription<String>? _liveTranscriptSub;
  StreamSubscription<Object?>? _liveErrorSub;
  LocalVoiceRecording? _localVoiceSession;
  StreamSubscription<Duration>? _localDurationSub;
  Duration _localElapsed = Duration.zero;
  bool _localLocked = false;
  bool _localPaused = false;
  bool _cancelGesture = false;

  bool get _isRecording => _localVoiceSession != null;

  AppUser get currentUser => widget.viewer ?? SampleData.me;

  String get _peerName => widget.peerName ?? _fallbackPeerName();

  String get _peerId {
    if (widget.peerId != null && widget.peerId!.isNotEmpty) {
      return widget.peerId!;
    }
    if (widget.conversationId == 'c1') {
      final other = SampleData.users.where((u) => u.id != currentUser.id);
      return other.isNotEmpty ? other.first.id : widget.conversationId;
    }
    return widget.conversationId;
  }

  String get _conversationId {
    if (widget.conversationId.contains('_')) {
      return widget.conversationId;
    }
    if (widget.peerId != null && widget.peerId!.isNotEmpty) {
      return ChatService.pairId(currentUser.id, widget.peerId!);
    }
    return ChatService.pairId(currentUser.id, _peerId);
  }

  String _fallbackPeerName() {
    if (widget.peerName != null && widget.peerName!.isNotEmpty) {
      return widget.peerName!;
    }
    for (final user in SampleData.users) {
      if (user.id == widget.conversationId) {
        return user.name;
      }
    }
    return 'Conversation';
  }

  @override
  void initState() {
    super.initState();
    _chatService = widget.chatService ?? ChatService();
    _chatService.resetMessagesPagination();
    _translation = widget.translation;
    _voice = widget.voiceService;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _translation ??=
        widget.translation ??
        maybeRead<TranslationService>(context) ??
        TranslationService();
    // Ne pas lire `_chatService.translation` ici : certains fakes de test
    // n'implémentent pas ce getter optionnel.
    _voice ??= widget.voiceService ?? maybeRead<VoiceService>(context);
  }

  @override
  void dispose() {
    unawaited(_liveTranscriptSub?.cancel());
    unawaited(_localDurationSub?.cancel());
    unawaited(_liveErrorSub?.cancel());
    unawaited(_liveTranscription.dispose());
    unawaited(_localAudioRecorder.dispose());
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadOlderMessages() async {
    if (_loadingOlder || _noMoreOlder) return;
    setState(() => _loadingOlder = true);

    try {
      final older = await _chatService.loadMessagesPage(
        _conversationId,
        limit: 30,
      );
      if (!mounted) return;

      setState(() {
        if (older.isEmpty) {
          _noMoreOlder = true;
        } else {
          final seen = _olderMessages.map((message) => message.id).toSet();
          for (final message in older) {
            if (seen.add(message.id)) {
              _olderMessages.add(message);
            }
          }
          if (_olderMessages.length > 180) {
            _olderMessages.removeRange(0, _olderMessages.length - 180);
          }
        }
        _loadingOlder = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      return;
    }

    _controller.clear();

    final message = ChatMessage(
      id: '',
      conversationId: _conversationId,
      senderId: currentUser.id,
      senderName: currentUser.name,
      originalText: text,
      originalLang: currentUser.preferredLang,
      targetLang: currentUser.preferredLang.other,
      type: MessageType.text,
      createdAt: DateTime.now(),
    );

    await _chatService.sendMessage(message);
    _scrollToBottom();
  }

  Future<void> _sendVoiceTranscript(String text) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return;
    final message = ChatMessage(
      id: '',
      conversationId: _conversationId,
      senderId: currentUser.id,
      senderName: currentUser.name,
      originalText: cleaned,
      originalLang: currentUser.preferredLang,
      targetLang: currentUser.preferredLang.other,
      type: MessageType.voice,
      createdAt: DateTime.now(),
    );
    await _chatService.sendMessage(message);
    _scrollToBottom();
  }

  // --- Enregistrement maintenir / relâcher / verrouiller -------------------

  Future<void> _startRecording() async {
    if (_localVoiceSession != null || _starting) return;
    setState(() => _starting = true);

    try {
      final session = await _localAudioRecorder.start();
      if (!mounted) {
        await session?.recorder.cancel();
        return;
      }
      if (session == null) {
        setState(() => _starting = false);
        _snack(AppStrings.of(context).micDenied);
        return;
      }

      _localVoiceSession = session;
      _localLocked = false;
      _localPaused = false;
      _localElapsed = Duration.zero;

      await _liveTranscriptSub?.cancel();
      _liveTranscriptSub = _liveTranscription.transcript.listen((text) {
        if (!mounted) return;
        setState(() {
          _controller.text = text;
          _controller.selection = TextSelection.collapsed(offset: text.length);
        });
      });

      await _liveErrorSub?.cancel();
      _liveErrorSub = _liveTranscription.errors.listen((error) {
        debugPrint('EasyChat Live transcription error: $error');
      });

      unawaited(
        _liveTranscription.connect().then((connected) {
          if (!connected) {
            debugPrint('EasyChat Live transcription: session not connected');
          }
        }),
      );

      session.pcm.listen((chunk) {
        unawaited(_liveTranscription.sendPcm(chunk));
      });

      await _localDurationSub?.cancel();
      _localDurationSub = session.duration.listen((duration) {
        if (!mounted) return;
        setState(() => _localElapsed = duration);
      });
      setState(() => _starting = false);
    } catch (_) {
      if (mounted) {
        setState(() => _starting = false);
        _snack(AppStrings.of(context).micDenied);
      }
    }
  }

  void _lockRecording() {
    if (_localVoiceSession == null || _localLocked) return;
    setState(() => _localLocked = true);
  }

  Future<void> _finishRecording({bool cancelled = false}) async {
    if (_localVoiceSession == null) return;

    if (cancelled || _cancelGesture) {
      await _cancelLocalRecording();
      return;
    }

    if (_localLocked) return;

    await _sendLocalRecording();
  }

  Future<void> _sendLocalRecording() async {
    final strings = AppStrings.of(context);
    await _liveTranscription.disconnect();
    final path = await _localAudioRecorder.stop();
    await _cleanupLocalRecording();
    if (path == null) {
      if (mounted) _snack(strings.noSpeechDetected);
      return;
    }
    final draft = _controller.text.trim();
    await _sendVoiceTranscript(draft.isNotEmpty ? draft : strings.voicePost);
  }

  Future<void> _cancelLocalRecording() async {
    await _liveTranscription.disconnect();
    await _localAudioRecorder.cancel();
    await _cleanupLocalRecording();
  }

  Future<void> _toggleLocalPause() async {
    if (_localVoiceSession == null) return;
    if (_localPaused) {
      await _localAudioRecorder.resume();
    } else {
      await _localAudioRecorder.pause();
    }
    if (mounted) setState(() => _localPaused = !_localPaused);
  }

  Future<void> _cleanupLocalRecording() async {
    await _localDurationSub?.cancel();
    _localDurationSub = null;
    _localVoiceSession = null;
    _localLocked = false;
    _localPaused = false;
    _cancelGesture = false;
    _localElapsed = Duration.zero;
    if (mounted) setState(() {});
  }

  Future<void> _legacyVoiceInput() async {
    if (widget.onVoiceInput == null) return;
    final text = await widget.onVoiceInput!.call();
    if (text == null || text.trim().isEmpty) return;
    await _sendVoiceTranscript(text.trim());
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // --- Traduction / transcription / lecture -------------------------------

  Future<void> _toggleTranslation(ChatMessage message) async {
    final key = '${message.id}:${AppStrings.of(context).language.code}';
    if (_expandedTranslations.contains(key)) {
      setState(() => _expandedTranslations.remove(key));
      return;
    }
    setState(() => _expandedTranslations.add(key));

    final cached = _translationCache[key];
    if (cached != null || _pendingTranslations.contains(key)) return;

    _pendingTranslations.add(key);
    final service = _translation;
    try {
      final result = await service!.translate(
        message.originalText,
        from: message.originalLang,
        to: AppStrings.of(context).language,
      );
      if (mounted) {
        _translationCache[key] = result;
        setState(() {});
      }
    } catch (_) {
      if (mounted) {
        _translationCache[key] = message.displayText;
        setState(() {});
      }
    } finally {
      _pendingTranslations.remove(key);
    }
  }

  void _toggleTranscript(String id) {
    setState(() {
      if (_expandedTranscripts.contains(id)) {
        _expandedTranscripts.remove(id);
      } else {
        _expandedTranscripts.add(id);
      }
    });
  }

  Future<void> _handleSpeak(ChatMessage message) async {
    if (widget.onSpeak == null) return;
    await widget.onSpeak!(message.originalText, message.originalLang);
  }

  Widget _buildMessageBubble(
    BuildContext context,
    ChatMessage message,
    AppStrings strings,
  ) {
    final isMine = message.senderId == currentUser.id;
    final scheme = Theme.of(context).colorScheme;
    final bgColor = isMine ? scheme.primary : scheme.surfaceContainerHighest;
    final fgColor = isMine ? scheme.onPrimary : scheme.onSurface;
    final key = '${message.id}:${strings.language.code}';
    final showTranslation = _expandedTranslations.contains(key);
    final translated = _translationCache[key];
    final showTranscript = _expandedTranscripts.contains(message.id);

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message.senderName,
                style: TextStyle(
                  color: fgColor.withValues(alpha: 0.78),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                message.originalText,
                style: TextStyle(color: fgColor, fontSize: 15),
              ),
              if (showTranslation) ...[
                const SizedBox(height: 8),
                Divider(height: 1, color: fgColor.withValues(alpha: 0.2)),
                const SizedBox(height: 6),
                Text(
                  strings.translatedInto,
                  style: TextStyle(
                    color: fgColor.withValues(alpha: 0.7),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                if (translated == null && _pendingTranslations.contains(key))
                  SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fgColor,
                    ),
                  )
                else
                  Text(
                    translated ?? message.displayText,
                    style: TextStyle(
                      color: fgColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
              if (message.type == MessageType.voice && showTranscript) ...[
                const SizedBox(height: 6),
                Text(
                  '${strings.transcriptionLabel} ${message.originalText}',
                  style: TextStyle(
                    color: fgColor.withValues(alpha: 0.85),
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (message.type == MessageType.voice)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        onTap: () => _toggleTranscript(message.id),
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.closed_caption_outlined,
                                size: 15,
                                color: fgColor.withValues(alpha: 0.9),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                strings.transcribe,
                                style: TextStyle(
                                  color: fgColor.withValues(alpha: 0.95),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  InkWell(
                    onTap: () => unawaited(_toggleTranslation(message)),
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.translate,
                            size: 15,
                            color: fgColor.withValues(alpha: 0.9),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            showTranslation
                                ? strings.hideTranslation
                                : strings.translate,
                            style: TextStyle(
                              color: fgColor.withValues(alpha: 0.95),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => unawaited(_handleSpeak(message)),
                    icon: Icon(
                      Icons.volume_up_rounded,
                      size: 17,
                      color: fgColor.withValues(alpha: 0.9),
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    tooltip: strings.listenAloud,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecordingOverlay(AppStrings strings) {
    final seconds = _localElapsed.inSeconds;
    final clock =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
        '${(seconds % 60).toString().padLeft(2, '0')}';

    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.45),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: const [
                    BoxShadow(
                      blurRadius: 18,
                      color: Colors.black26,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: Colors.redAccent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          clock,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        Text(
                          _localLocked
                              ? strings.recordingLocked
                              : strings.swipeUpToLock,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Text(
                        _controller.text.isEmpty
                            ? strings.holdToRecord
                            : _controller.text,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: () =>
                              unawaited(_finishRecording(cancelled: true)),
                          icon: const Icon(Icons.close_rounded),
                          label: Text(strings.cancel),
                          style: TextButton.styleFrom(
                            foregroundColor: Theme.of(
                              context,
                            ).colorScheme.error,
                          ),
                        ),
                        if (_localLocked) ...[
                          IconButton(
                            tooltip: _localPaused ? 'Reprendre' : 'Pause',
                            onPressed: () => unawaited(_toggleLocalPause()),
                            icon: Icon(
                              _localPaused
                                  ? Icons.play_arrow_rounded
                                  : Icons.pause_rounded,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Supprimer',
                            onPressed: () => unawaited(_cancelLocalRecording()),
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                          const Spacer(),
                          FilledButton.icon(
                            onPressed: () => unawaited(_sendLocalRecording()),
                            icon: const Icon(Icons.send_rounded),
                            label: Text(strings.sendRecording),
                          ),
                        ] else
                          Text(
                            strings.releaseToSend,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_peerName),
        actions: [
          IconButton(
            tooltip: strings.voiceCall,
            onPressed: () => Navigator.of(context).pushNamed(
              AppRoutes.call,
              arguments: {
                'callId': ChatService.pairId(currentUser.id, _peerId),
                'peerId': _peerId,
                'peerName': _peerName,
                'isCaller': true,
              },
            ),
            icon: const Icon(Icons.call_outlined),
          ),
          IconButton(
            tooltip: strings.settingsTooltip,
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: StreamBuilder<List<ChatMessage>>(
                  stream: _chatService.watchMessages(_conversationId),
                  builder: (context, snapshot) {
                    final liveMessages = snapshot.data ?? const <ChatMessage>[];
                    final messages = <ChatMessage>[];
                    final seenMessageIds = <String>{};
                    for (final message in [
                      ..._olderMessages,
                      ...liveMessages,
                    ]) {
                      if (seenMessageIds.add(message.id)) {
                        messages.add(message);
                      }
                    }
                    messages.sort((a, b) {
                      final left =
                          a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                      final right =
                          b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                      return left.compareTo(right);
                    });

                    if (snapshot.connectionState == ConnectionState.waiting &&
                        messages.isEmpty) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (messages.isEmpty) {
                      return ListView(
                        children: [
                          const SizedBox(height: 120),
                          Center(child: Text(strings.startChatting)),
                        ],
                      );
                    }

                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      _scrollToBottom();
                    });

                    return RefreshIndicator(
                      onRefresh: () async {
                        setState(() {});
                        await Future<void>.delayed(
                          const Duration(milliseconds: 350),
                        );
                      },
                      child: ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(12),
                        addAutomaticKeepAlives: false,
                        itemCount: messages.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Center(
                                child: _loadingOlder
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : _noMoreOlder
                                    ? const SizedBox.shrink()
                                    : TextButton(
                                        onPressed: () =>
                                            unawaited(_loadOlderMessages()),
                                        child: const Text(
                                          'Messages précédents',
                                        ),
                                      ),
                              ),
                            );
                          }
                          return _buildMessageBubble(
                            context,
                            messages[index - 1],
                            strings,
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                  child: Row(
                    children: [
                      GestureDetector(
                        onLongPressStart: (details) {
                          _pressOrigin = details.globalPosition;
                          unawaited(_startRecording());
                        },
                        onLongPressMoveUpdate: (details) {
                          final origin = _pressOrigin;
                          if (origin == null || _localLocked) return;
                          if (details.globalPosition.dy - origin.dy < -55) {
                            _lockRecording();
                            return;
                          }
                          if (origin.dx - details.globalPosition.dx > 55) {
                            setState(() => _cancelGesture = true);
                          } else {
                            setState(() => _cancelGesture = false);
                          }
                        },
                        onLongPressEnd: (_) => unawaited(_finishRecording()),
                        onLongPressCancel: () =>
                            unawaited(_finishRecording(cancelled: true)),
                        onTap: widget.onVoiceInput == null
                            ? () => _snack(strings.micUnavailable)
                            : () => unawaited(_legacyVoiceInput()),
                        child: Semantics(
                          button: true,
                          label: strings.holdToRecord,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _isRecording
                                  ? theme.colorScheme.errorContainer
                                  : null,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _isRecording
                                  ? Icons.mic_rounded
                                  : Icons.mic_none_rounded,
                              color: _isRecording
                                  ? theme.colorScheme.onErrorContainer
                                  : theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => unawaited(_sendMessage()),
                          decoration: InputDecoration(
                            hintText: strings.writeMessage,
                            isDense: true,
                            filled: true,
                            fillColor: theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.45),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        onPressed: () => unawaited(_sendMessage()),
                        icon: const Icon(Icons.send_rounded),
                        tooltip: strings.send,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_isRecording) _buildRecordingOverlay(strings),
        ],
      ),
    );
  }
}
