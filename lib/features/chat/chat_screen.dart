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
import 'package:easy_chat/services/voice/firebase_live_transcription_service.dart';
import 'package:easy_chat/services/voice/local_audio_recorder.dart';
import 'package:easy_chat/services/voice/voice_service.dart';
import 'package:easy_chat/theme/app_theme.dart';
import 'package:easy_chat/theme/easy_chat_chrome.dart';
import 'chat_service.dart';

enum _MessageSendStatus { sending, sent, failed }

/// Message local affiché immédiatement avant la confirmation Firestore.
class _PendingMessage {
  _PendingMessage({required this.message});

  final ChatMessage message;
  _MessageSendStatus status = _MessageSendStatus.sending;
  String? sentId;
}

/// Écran de discussion & enregistrement vocal fidèle aux maquettes HTML
/// Discussion et Vocal (clair & sombre).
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
  final List<_PendingMessage> _pendingMessages = <_PendingMessage>[];
  String? _lastNewestMessageId;
  bool _loadingOlder = false;
  bool _noMoreOlder = false;
  final Set<String> _expandedTranslations = <String>{};
  final Set<String> _expandedTranscripts = <String>{};
  final Set<String> _pendingTranslations = <String>{};

  bool _starting = false;
  bool _hasText = false;
  bool _sendAsVoice = true;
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
    _chatService.resetMessagesPagination(_conversationId);
    _translation = widget.translation;
    _voice = widget.voiceService;
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final nonEmpty = _controller.text.trim().isNotEmpty;
    if (nonEmpty != _hasText && mounted) {
      setState(() => _hasText = nonEmpty);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _translation ??=
        widget.translation ??
        maybeRead<TranslationService>(context) ??
        TranslationService();
    _voice ??= widget.voiceService ?? maybeRead<VoiceService>(context);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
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
    final beforeMax = _scrollController.hasClients
        ? _scrollController.position.maxScrollExtent
        : null;

    try {
      final older = await _chatService.loadMessagesPage(
        _conversationId,
        limit: 30,
      );
      if (!mounted) return;

      final seen = _olderMessages.map((message) => message.id).toSet();
      var added = 0;
      for (final message in older) {
        if (seen.add(message.id)) {
          _olderMessages.add(message);
          added++;
        }
      }
      if (_olderMessages.length > 180) {
        _olderMessages.removeRange(0, _olderMessages.length - 180);
      }
      setState(() {
        if (older.isEmpty || added == 0) {
          _noMoreOlder = true;
        }
        _loadingOlder = false;
      });
      // Conserver la position de lecture : on ne redescend pas en bas quand
      // on a chargé d'anciens messages.
      if (beforeMax != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_scrollController.hasClients) return;
          final delta = _scrollController.position.maxScrollExtent - beforeMax;
          if (delta > 0) {
            _scrollController.jumpTo(_scrollController.offset + delta);
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loadingOlder = false);
        _snack('Impossible de charger les messages précédents.');
      }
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

  Future<void> _sendMessage({MessageType type = MessageType.text}) async {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      return;
    }

    _controller.clear();
    final now = DateTime.now();

    final message = ChatMessage(
      id: 'pending-${now.microsecondsSinceEpoch}',
      conversationId: _conversationId,
      senderId: currentUser.id,
      senderName: currentUser.name,
      originalText: text,
      originalLang: currentUser.preferredLang,
      targetLang: currentUser.preferredLang.other,
      type: type,
      createdAt: now,
    );

    await _enqueueSend(message);
  }

  Future<void> _sendVoiceTranscript(
    String text, {
    MessageType type = MessageType.voice,
  }) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return;
    final now = DateTime.now();
    final message = ChatMessage(
      id: 'pending-${now.microsecondsSinceEpoch}',
      conversationId: _conversationId,
      senderId: currentUser.id,
      senderName: currentUser.name,
      originalText: cleaned,
      originalLang: currentUser.preferredLang,
      targetLang: currentUser.preferredLang.other,
      type: type,
      createdAt: now,
    );
    await _enqueueSend(message);
  }

  Future<void> _enqueueSend(ChatMessage message) async {
    final pending = _PendingMessage(message: message);
    setState(() => _pendingMessages.add(pending));
    _scrollToBottom();
    await _deliverPending(pending);
  }

  Future<void> _deliverPending(_PendingMessage pending) async {
    try {
      final saved = await _chatService.sendMessage(pending.message);
      if (!mounted) return;
      setState(() {
        pending.status = _MessageSendStatus.sent;
        pending.sentId = saved.id;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => pending.status = _MessageSendStatus.failed);
    }
  }

  Future<void> _retryPending(_PendingMessage pending) async {
    if (pending.status == _MessageSendStatus.sending) return;
    setState(() {
      pending.status = _MessageSendStatus.sending;
      pending.sentId = null;
    });
    await _deliverPending(pending);
  }

  void _handleNewestMessage(String? newestId) {
    if (newestId == null || newestId == _lastNewestMessageId) return;
    final firstLoad = _lastNewestMessageId == null;
    _lastNewestMessageId = newestId;
    if (firstLoad || !_loadingOlder) {
      _scrollToBottom();
    }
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
      _sendAsVoice = true;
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
    final sendType = _sendAsVoice ? MessageType.voice : MessageType.text;
    await _liveTranscription.disconnect();
    final path = await _localAudioRecorder.stop();
    final draft = _controller.text.trim();
    _controller.clear();
    await _cleanupLocalRecording();
    if (path == null) {
      if (mounted) _snack(strings.noSpeechDetected);
      return;
    }
    await _sendVoiceTranscript(
      draft.isNotEmpty ? draft : strings.voicePost,
      type: sendType,
    );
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
    final bgColor = isMine ? context.ecPrimary : context.ecSurface;
    final fgColor = isMine ? context.ecOnPrimary : context.ecText;
    final key = '${message.id}:${strings.language.code}';
    final showTranslation = _expandedTranslations.contains(key);
    final translated = _translationCache[key];
    final showTranscript = _expandedTranscripts.contains(message.id);
    final isVoice = message.type == MessageType.voice;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isMine ? 280 : 290),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(20),
            border: isMine
                ? null
                : Border.all(color: context.ecBorder, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isVoice) ...[
                Row(
                  children: [
                    Material(
                      color: isMine ? context.ecOnPrimary : context.ecPrimary,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => unawaited(_handleSpeak(message)),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(
                            Icons.play_arrow_rounded,
                            size: 24,
                            color: isMine
                                ? context.ecPrimary
                                : context.ecOnPrimary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: EasyChatWaveform(
                        color: isMine
                            ? fgColor.withValues(alpha: 0.78)
                            : context.ecMuted,
                        height: 28,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '0:14',
                      style: TextStyle(fontSize: 12, color: fgColor),
                    ),
                  ],
                ),
                if (showTranscript) ...[
                  const SizedBox(height: 8),
                  Text(
                    message.originalText,
                    style: TextStyle(
                      color: fgColor,
                      fontSize: 14,
                      height: 1.35,
                    ),
                  ),
                ],
                if (showTranslation) ...[
                  const SizedBox(height: 8),
                  Text(
                    translated ?? message.displayText,
                    style: TextStyle(
                      color: fgColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    strings.translatedInto,
                    style: TextStyle(
                      color: isMine
                          ? fgColor.withValues(alpha: 0.78)
                          : context.ecMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: Material(
                    color: isMine
                        ? fgColor.withValues(alpha: 0.16)
                        : context.ecSoft,
                    shape: StadiumBorder(
                      side: isMine
                          ? BorderSide.none
                          : BorderSide(color: context.ecBorder),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => unawaited(_toggleTranslation(message)),
                      child: Center(
                        child: Text(
                          showTranslation
                              ? strings.hideTranslation
                              : strings.translate,
                          style: TextStyle(
                            color: isMine ? fgColor : context.ecOnSoft,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: InkWell(
                    onTap: () => _toggleTranscript(message.id),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Text(
                        strings.transcribe,
                        style: TextStyle(
                          fontSize: 12,
                          color: isMine
                              ? fgColor.withValues(alpha: 0.8)
                              : context.ecMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ] else ...[
                Text(
                  message.originalText,
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 15,
                    height: 1.4,
                  ),
                ),
                if (showTranslation) ...[
                  const SizedBox(height: 8),
                  if (translated == null && _pendingTranslations.contains(key))
                    SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: fgColor,
                      ),
                    )
                  else ...[
                    Text(
                      translated ?? message.displayText,
                      style: TextStyle(
                        color: fgColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.translatedInto,
                      style: TextStyle(
                        color: isMine
                            ? fgColor.withValues(alpha: 0.78)
                            : context.ecMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => unawaited(_toggleTranslation(message)),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: 2,
                        ),
                        child: Text(
                          showTranslation
                              ? strings.hideTranslation
                              : strings.translate,
                          style: TextStyle(
                            color: isMine
                                ? fgColor.withValues(alpha: 0.85)
                                : context.ecMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: () => unawaited(_handleSpeak(message)),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.volume_up_outlined,
                          size: 15,
                          color: isMine
                              ? fgColor.withValues(alpha: 0.85)
                              : context.ecMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPendingBubble(
    BuildContext context,
    _PendingMessage pending,
    AppStrings strings,
  ) {
    final failed = pending.status == _MessageSendStatus.failed;
    final sending = pending.status == _MessageSendStatus.sending;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 6),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: context.ecPrimary,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                pending.message.originalText,
                style: TextStyle(
                  color: context.ecOnPrimary,
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 6, bottom: 6),
          child: failed
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 14,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Échec de l’envoi',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () => unawaited(_retryPending(pending)),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Text(
                          'Réessayer',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: context.ecPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (sending)
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 1.6),
                      )
                    else
                      Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: context.ecMuted,
                      ),
                    const SizedBox(width: 4),
                    Text(
                      sending ? 'Envoi en cours…' : 'Envoyé',
                      style: TextStyle(fontSize: 12, color: context.ecMuted),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  /// Panneau vocal intégré dans la feuille (fidèle aux maquettes HTML Vocal).
  Widget _buildRecordingPanel(AppStrings strings) {
    final seconds = _localElapsed.inSeconds;
    final clock =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EasyChatCard(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 72),
                child: Text(
                  _controller.text.isEmpty
                      ? (_localLocked
                            ? strings.recordingLocked
                            : strings.holdToRecord)
                      : _controller.text,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.4,
                    color: _controller.text.isEmpty
                        ? context.ecMuted
                        : context.ecText,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  clock,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.ecText,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: EasyChatWaveform(
                    color: context.ecPrimary,
                    height: 28,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SizedBox(
                  width: 110,
                  child: EasyChatPillButton(
                    label: strings.cancel,
                    primary: false,
                    onPressed: () =>
                        unawaited(_finishRecording(cancelled: true)),
                  ),
                ),
                Material(
                  color: context.ecSurface,
                  shape: CircleBorder(
                    side: BorderSide(color: context.ecBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => unawaited(_toggleLocalPause()),
                    child: SizedBox(
                      width: 56,
                      height: 56,
                      child: Icon(
                        _localPaused
                            ? Icons.play_arrow_rounded
                            : Icons.pause_rounded,
                        size: 24,
                        color: context.ecText,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 110,
                  child: EasyChatPillButton(
                    label: strings.sendRecording,
                    primary: true,
                    onPressed: () => unawaited(_sendLocalRecording()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: EasyChatPillButton(
                    label: 'En vocal',
                    primary: _sendAsVoice,
                    onPressed: () => setState(() => _sendAsVoice = true),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: EasyChatPillButton(
                    label: 'En texte',
                    primary: !_sendAsVoice,
                    onPressed: () => setState(() => _sendAsVoice = false),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposer(AppStrings strings) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => unawaited(_sendMessage()),
                style: TextStyle(fontSize: 15, color: context.ecText),
                decoration: InputDecoration(
                  hintText: strings.writeMessage,
                  hintStyle: TextStyle(fontSize: 15, color: context.ecMuted),
                  filled: true,
                  fillColor: context.ecSurface,
                  constraints: const BoxConstraints(minHeight: 52),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide(color: context.ecBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide(color: context.ecBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide(color: context.ecPrimary, width: 1.5),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            if (_hasText)
              Semantics(
                button: true,
                label: strings.send,
                child: Material(
                  color: context.ecPrimary,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => unawaited(_sendMessage()),
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: Icon(
                        Icons.send_rounded,
                        size: 22,
                        color: context.ecOnPrimary,
                      ),
                    ),
                  ),
                ),
              )
            else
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
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: context.ecPrimary,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.mic_none_rounded,
                      size: 24,
                      color: context.ecOnPrimary,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);

    return EasyChatHeaderSheet(
      header: EasyChatHeaderTitle(
        title: _peerName,
        subtitle: _isRecording ? 'Enregistrement en cours' : 'En ligne',
        showBack: true,
        backTooltip: strings.back,
        onBack: () => Navigator.of(context).maybePop(),
        trailing: EasyChatHeaderCircleButton(
          icon: Icons.phone_outlined,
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
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: _chatService.watchMessages(_conversationId),
              builder: (context, snapshot) {
                final liveMessages = snapshot.data ?? const <ChatMessage>[];
                final messages = <ChatMessage>[];
                final seenMessageIds = <String>{};
                for (final message in [..._olderMessages, ...liveMessages]) {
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

                final confirmedIds = liveMessages
                    .map((message) => message.id)
                    .toSet();
                final pendingVisible = _pendingMessages.where((pending) {
                  if (pending.status == _MessageSendStatus.sent &&
                      pending.sentId != null &&
                      confirmedIds.contains(pending.sentId)) {
                    return false;
                  }
                  return true;
                }).toList(growable: false);

                _handleNewestMessage(
                  messages.isEmpty ? null : messages.last.id,
                );

                if (snapshot.connectionState == ConnectionState.waiting &&
                    messages.isEmpty &&
                    pendingVisible.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError &&
                    messages.isEmpty &&
                    pendingVisible.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Impossible de charger les messages.',
                          style: TextStyle(color: context.ecMuted),
                        ),
                        TextButton(
                          onPressed: () => setState(() {}),
                          child: const Text('Réessayer'),
                        ),
                      ],
                    ),
                  );
                }

                if (messages.isEmpty && pendingVisible.isEmpty) {
                  return ListView(
                    children: [
                      const SizedBox(height: 100),
                      Center(
                        child: Text(
                          strings.startChatting,
                          style: TextStyle(color: context.ecMuted),
                        ),
                      ),
                    ],
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    setState(() {});
                    await Future<void>.delayed(
                      const Duration(milliseconds: 350),
                    );
                  },
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    addAutomaticKeepAlives: false,
                    itemCount: messages.length + 1 + pendingVisible.length,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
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
                                    child: const Text('Messages précédents'),
                                  ),
                          ),
                        );
                      }
                      final messageIndex = index - 1;
                      if (messageIndex < messages.length) {
                        return _buildMessageBubble(
                          context,
                          messages[messageIndex],
                          strings,
                        );
                      }
                      return _buildPendingBubble(
                        context,
                        pendingVisible[messageIndex - messages.length],
                        strings,
                      );
                    },
                  ),
                );
              },
            ),
          ),
          if (_isRecording)
            _buildRecordingPanel(strings)
          else
            _buildComposer(strings),
        ],
      ),
    );
  }
}
