import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:easy_chat/services/notifications/push_notification_service.dart';
import 'package:easy_chat/services/translation/translation_service.dart';
import 'package:easy_chat/services/voice/firebase_live_transcription_service.dart';
import 'package:easy_chat/services/voice/local_audio_recorder.dart';
import 'package:easy_chat/services/voice/voice_note_codec.dart';
import 'package:easy_chat/services/voice/voice_service.dart';
import 'package:easy_chat/theme/app_theme.dart';
import 'package:easy_chat/theme/easy_chat_chrome.dart';
import 'chat_service.dart';

enum _MessageSendStatus { sending, sent, failed }

/// Message local affiché immédiatement avant la confirmation Firestore.
class _PendingMessage {
  _PendingMessage({required this.message, this.voiceNote});

  final ChatMessage message;
  final VoiceNote? voiceNote;
  _MessageSendStatus status = _MessageSendStatus.sending;
  String? sentId;
}

/// Écran de discussion & enregistrement vocal fidèle aux maquettes HTML
/// Discussion et Vocal (clair & sombre).
class ChatScreen extends StatefulWidget {
  final String conversationId;
  final AppUser? viewer;
  final Future<String?> Function()? onVoiceInput;
  final Future<bool> Function(String text, AppLanguage lang)? onSpeak;
  final ChatService? chatService;
  final TranslationService? translation;
  final VoiceService? voiceService;
  final PushNotificationService? notifications;
  final String? peerId;
  final String? peerName;
  final LocalAudioRecorder? audioRecorder;
  final FirebaseLiveTranscriptionService? liveTranscription;

  const ChatScreen({
    super.key,
    this.conversationId = 'c1',
    this.viewer,
    this.onVoiceInput,
    this.onSpeak,
    this.chatService,
    this.translation,
    this.voiceService,
    this.notifications,
    this.peerId,
    this.peerName,
    this.audioRecorder,
    this.liveTranscription,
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
  Offset? _pressOrigin;
  late final LocalAudioRecorder _localAudioRecorder;
  late final FirebaseLiveTranscriptionService _liveTranscription;
  StreamSubscription<String>? _liveTranscriptSub;
  StreamSubscription<Object?>? _liveErrorSub;
  StreamSubscription<Uint8List>? _livePcmSub;
  LocalVoiceRecording? _localVoiceSession;
  StreamSubscription<Duration>? _localDurationSub;
  StreamSubscription<double>? _localLevelSub;
  StreamSubscription<void>? _localLimitSub;
  Duration _localElapsed = Duration.zero;
  List<double> _localLevels = List<double>.filled(34, 0.08);
  bool _localLocked = false;
  bool _localPaused = false;
  bool _cancelGesture = false;
  bool _finishingLocal = false;
  bool _liveErrorShown = false;
  String _lastLiveTranscript = '';

  AudioPlayer? _audioPlayer;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration>? _playerPositionSub;
  StreamSubscription<Duration>? _playerDurationSub;
  String? _playingMessageId;
  String? _voiceLoadingId;
  PlayerState _voicePlayerState = PlayerState.stopped;
  Duration _playbackPosition = Duration.zero;
  Duration _playbackDuration = Duration.zero;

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
    _localAudioRecorder = widget.audioRecorder ?? LocalAudioRecorder();
    _liveTranscription =
        widget.liveTranscription ?? FirebaseLiveTranscriptionService();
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
    unawaited(_liveErrorSub?.cancel());
    unawaited(_livePcmSub?.cancel());
    unawaited(_localDurationSub?.cancel());
    unawaited(_localLevelSub?.cancel());
    unawaited(_localLimitSub?.cancel());
    unawaited(_playerStateSub?.cancel());
    unawaited(_playerPositionSub?.cancel());
    unawaited(_playerDurationSub?.cancel());
    unawaited(_audioPlayer?.dispose());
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
        viewerId: currentUser.id,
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
      recipientId: _peerId,
      participantIds: <String>[currentUser.id, _peerId]..sort(),
      senderName: currentUser.name,
      originalText: text,
      originalLang: currentUser.preferredLang,
      targetLang: currentUser.preferredLang.other,
      type: type,
      createdAt: now,
    );

    await _enqueueSend(message);
  }

  Future<bool> _sendVoiceTranscript(
    String text, {
    MessageType type = MessageType.voice,
    VoiceNote? voiceNote,
  }) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return false;
    final now = DateTime.now();
    final message = ChatMessage(
      id: 'pending-${now.microsecondsSinceEpoch}',
      conversationId: _conversationId,
      senderId: currentUser.id,
      recipientId: _peerId,
      participantIds: <String>[currentUser.id, _peerId]..sort(),
      senderName: currentUser.name,
      originalText: cleaned,
      originalLang: currentUser.preferredLang,
      targetLang: currentUser.preferredLang.other,
      type: type,
      createdAt: now,
    );
    return _enqueueSend(message, voiceNote: voiceNote);
  }

  Future<bool> _enqueueSend(ChatMessage message, {VoiceNote? voiceNote}) async {
    final pending = _PendingMessage(message: message, voiceNote: voiceNote);
    setState(() => _pendingMessages.add(pending));
    _scrollToBottom();
    return _deliverPending(pending);
  }

  Future<bool> _deliverPending(_PendingMessage pending) async {
    try {
      final saved = await _chatService.sendMessage(
        pending.message,
        voiceNote: pending.voiceNote,
      );
      if (!mounted) return false;
      setState(() {
        pending.status = _MessageSendStatus.sent;
        pending.sentId = saved.id;
      });
      final notifications = widget.notifications;
      final recipientId = widget.peerId;
      if (notifications != null && recipientId != null) {
        unawaited(
          notifications.notifyMessageSent(
            messageId: saved.id,
            recipientId: recipientId,
          ),
        );
      }
      return true;
    } catch (_) {
      if (!mounted) return false;
      setState(() => pending.status = _MessageSendStatus.failed);
      return false;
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

  void _handleLiveTranscript(String text) {
    if (!mounted) return;
    final current = _controller.text;
    final String next;
    if (current == _lastLiveTranscript) {
      next = text;
    } else if (text.startsWith(_lastLiveTranscript)) {
      // L'utilisateur a modifié le texte pendant la dictée : on conserve ses
      // corrections et on ajoute seulement les nouveaux mots transcrits.
      next = current + text.substring(_lastLiveTranscript.length);
    } else {
      next = text;
    }
    _lastLiveTranscript = text;
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    if (mounted) setState(() {});
  }

  void _reportLiveError() {
    if (!mounted || _liveErrorShown) return;
    _liveErrorShown = true;
    _snack(AppStrings.of(context).transcriptionUnavailable);
  }

  Future<void> _startRecording() async {
    if (_localVoiceSession != null || _starting || _finishingLocal) return;
    setState(() => _starting = true);

    try {
      final session = await _localAudioRecorder.start();
      if (!mounted) {
        unawaited(_localAudioRecorder.cancel());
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
      _cancelGesture = false;
      _finishingLocal = false;
      _localElapsed = Duration.zero;
      _lastLiveTranscript = '';
      _liveErrorShown = false;
      _localLevels = List<double>.filled(34, 0.08);

      await _liveTranscriptSub?.cancel();
      _liveTranscriptSub = _liveTranscription.transcript.listen(
        _handleLiveTranscript,
      );

      await _liveErrorSub?.cancel();
      _liveErrorSub = _liveTranscription.errors.listen((error) {
        debugPrint('EasyChat Live transcription error: $error');
        _reportLiveError();
      });
      _liveTranscription.resetTranscript();

      // Ouvre la connexion puis transmet le PCM immédiatement : le service
      // garde en mémoire le début de la phrase tant que la session n'est pas
      // prête.
      final connectFuture = _liveTranscription.connect();
      await _livePcmSub?.cancel();
      _livePcmSub = session.pcm.listen((chunk) {
        if (_localPaused) return;
        unawaited(_liveTranscription.sendPcm(chunk));
      });
      unawaited(
        connectFuture.then((connected) {
          if (!connected) {
            debugPrint('EasyChat Live transcription: connexion refusée.');
            _reportLiveError();
          }
        }).catchError((Object error) {
          debugPrint('EasyChat Live transcription connect error: $error');
          _reportLiveError();
        }),
      );

      await _localDurationSub?.cancel();
      _localDurationSub = session.duration.listen((duration) {
        if (!mounted || _localPaused) return;
        setState(() => _localElapsed = duration);
      });

      await _localLevelSub?.cancel();
      _localLevelSub = session.levels.listen((level) {
        if (!mounted || _localPaused) return;
        setState(() {
          _localLevels = <double>[..._localLevels.skip(1), level];
        });
      });

      await _localLimitSub?.cancel();
      _localLimitSub = _localAudioRecorder.maxDurationReached.listen((_) {
        if (!mounted || _localVoiceSession == null) return;
        // À 2 minutes, l'enregistreur s'est arrêté : on fige le compteur/l'onde.
        if (!_localPaused && mounted) setState(() => _localPaused = true);
        unawaited(_finishVoiceRecording(sendVoice: true));
      });

      if (mounted) setState(() => _starting = false);
    } catch (_) {
      if (mounted) {
        setState(() => _starting = false);
        _snack(AppStrings.of(context).micDenied);
      }
      await _cleanupLocalRecording();
    }
  }

  void _lockRecording() {
    if (_localVoiceSession == null || _localLocked) return;
    setState(() => _localLocked = true);
  }

  Future<void> _finishRecording({bool cancelled = false}) async {
    if (_localVoiceSession == null || _finishingLocal) return;

    if (cancelled || _cancelGesture) {
      await _cancelLocalRecording();
      return;
    }

    if (_localLocked) return;

    await _finishVoiceRecording(sendVoice: true);
  }

  Future<void> _sendLocalRecording() => _finishVoiceRecording(sendVoice: true);

  Future<void> _sendLocalText() => _finishVoiceRecording(sendVoice: false);

  Future<void> _finishVoiceRecording({required bool sendVoice}) async {
    final session = _localVoiceSession;
    if (session == null || _finishingLocal) return;
    _finishingLocal = true;
    if (mounted) setState(() {});

    final strings = AppStrings.of(context);
    try {
      // En mode startStream, stop() ne fournit pas de fichier : le PCM déjà
      // capturé dans [session] sert à créer le WAV.
      await _localAudioRecorder.stop();
      // Laisse arriver les derniers mots de la transcription avant de fermer.
      await _liveTranscription.finish();
      await _liveTranscription.disconnect();

      final draft = _controller.text.trim();
      final pcm = session.pcmBytes;
      final duration = VoiceNoteCodec.durationOfPcm(pcm);

      if (sendVoice && pcm.isEmpty) {
        if (mounted) _snack(strings.noSpeechDetected);
        return;
      }
      if (!sendVoice && draft.isEmpty) {
        if (mounted) _snack(strings.noSpeechDetected);
        return;
      }

      final voiceNote = sendVoice
          ? VoiceNote(
              wavBytes: VoiceNoteCodec.pcmToWav(pcm),
              duration: duration,
            )
          : null;
      final text = draft.isNotEmpty ? draft : strings.voicePost;
      final sent = await _sendVoiceTranscript(
        text,
        type: sendVoice ? MessageType.voice : MessageType.text,
        voiceNote: voiceNote,
      );
      if (!mounted) return;
      if (sent) {
        // Le champ n'est vidé qu'une fois l'envoi confirmé.
        _controller.clear();
      } else {
        _snack(strings.sendFailedRetained);
      }
    } catch (_) {
      if (mounted) _snack(strings.sendFailedRetained);
    } finally {
      _finishingLocal = false;
      await _cleanupLocalRecording();
    }
  }

  Future<void> _cancelLocalRecording() async {
    if (_finishingLocal) return;
    _finishingLocal = true;
    try {
      await _liveTranscription.disconnect();
      await _localAudioRecorder.cancel();
      _controller.clear();
    } finally {
      _finishingLocal = false;
      await _cleanupLocalRecording();
    }
  }

  Future<void> _toggleLocalPause() async {
    if (_localVoiceSession == null || _finishingLocal) return;
    if (_localPaused) {
      await _localAudioRecorder.resume();
      if (mounted) setState(() => _localPaused = false);
    } else {
      await _localAudioRecorder.pause();
      if (mounted) setState(() => _localPaused = true);
    }
  }

  Future<void> _cleanupLocalRecording() async {
    final subs = <StreamSubscription<dynamic>?>[
      _localDurationSub,
      _localLevelSub,
      _localLimitSub,
      _livePcmSub,
      _liveTranscriptSub,
      _liveErrorSub,
    ];
    _localDurationSub = null;
    _localLevelSub = null;
    _localLimitSub = null;
    _livePcmSub = null;
    _liveTranscriptSub = null;
    _liveErrorSub = null;
    for (final sub in subs) {
      if (sub != null) unawaited(sub.cancel());
    }
    await _liveTranscription.disconnect();
    _localVoiceSession = null;
    _localLocked = false;
    _localPaused = false;
    _cancelGesture = false;
    _finishingLocal = false;
    _localElapsed = Duration.zero;
    _lastLiveTranscript = '';
    _liveErrorShown = false;
    _localLevels = List<double>.filled(34, 0.08);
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
    final targetLanguage = AppStrings.of(context).language;
    final sourceLanguage = message.detectedLang;
    // Déjà dans ma langue (détection réelle du texte) : rien à traduire.
    if (sourceLanguage == targetLanguage) return;
    final key = '${message.id}:${targetLanguage.code}';
    if (_expandedTranslations.contains(key)) {
      setState(() => _expandedTranslations.remove(key));
      return;
    }
    setState(() => _expandedTranslations.add(key));

    if (_translationCache.containsKey(key) ||
        _pendingTranslations.contains(key)) {
      return;
    }

    final stored = message.translatedText?.trim();
    if (stored != null &&
        stored.isNotEmpty &&
        message.targetLang == targetLanguage) {
      setState(() => _translationCache[key] = message.translatedText!);
      return;
    }

    _pendingTranslations.add(key);
    final service = _translation;
    try {
      if (service == null) {
        throw StateError('TranslationService indisponible');
      }
      final result = await service.translate(
        message.originalText,
        from: sourceLanguage,
        to: targetLanguage,
      );
      if (mounted) {
        _translationCache[key] = result;
        setState(() {});
      }
    } catch (_) {
      if (mounted) {
        _translationCache[key] = message.originalText;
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

  /// Choisit le texte réellement lu par le TTS et sa langue.
  ///
  /// - Si le message est déjà dans la langue de l'utilisateur, on lit
  ///   l'original avec la voix de cette langue.
  /// - Si la traduction est affichée, on lit la traduction dans la langue de
  ///   l'utilisateur (sa langue de téléphone).
  /// - Sinon on lit l'original dans sa langue d'origine : un texte français
  ///   n'est jamais lu avec une voix anglaise.
  ({String text, AppLanguage language}) _speechFor(
    ChatMessage message,
    AppLanguage viewerLanguage,
  ) {
    final sourceLanguage = message.detectedLang;
    if (sourceLanguage != viewerLanguage) {
      final key = '${message.id}:${viewerLanguage.code}';
      if (_expandedTranslations.contains(key)) {
        final cached = _translationCache[key];
        if (cached != null && cached.trim().isNotEmpty) {
          return (text: cached, language: viewerLanguage);
        }
        final stored = message.translatedText;
        if (stored != null &&
            stored.trim().isNotEmpty &&
            message.targetLang == viewerLanguage) {
          return (text: stored, language: viewerLanguage);
        }
      }
    }
    return (text: message.originalText, language: sourceLanguage);
  }

  Future<void> _handleSpeak(ChatMessage message) async {
    final callback = widget.onSpeak;
    if (callback == null) return;
    final viewerLanguage = AppStrings.of(context).language;
    final speech = _speechFor(message, viewerLanguage);
    final spoken = await callback(speech.text, speech.language);
    if (!mounted) return;
    if (!spoken) {
      _snack(AppStrings.of(context).voiceNotInstalled);
    }
  }

  static bool _hasStoredAudio(ChatMessage message) =>
      message.isVoice &&
      (message.audioUrl != null ||
          message.audioDurationMs != null ||
          message.audioSizeBytes != null);

  AudioPlayer _ensureAudioPlayer() {
    final existing = _audioPlayer;
    if (existing != null) return existing;
    final player = AudioPlayer();
    _audioPlayer = player;
    _playerStateSub = player.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() {
        _voicePlayerState = state;
        if (state == PlayerState.completed || state == PlayerState.stopped) {
          _playingMessageId = null;
          _voiceLoadingId = null;
          _playbackPosition = Duration.zero;
        }
      });
    });
    _playerPositionSub = player.onPositionChanged.listen((position) {
      if (!mounted || _playingMessageId == null) return;
      setState(() => _playbackPosition = position);
    });
    _playerDurationSub = player.onDurationChanged.listen((duration) {
      if (!mounted) return;
      setState(() => _playbackDuration = duration);
    });
    return player;
  }

  Future<void> _stopPlayback() async {
    final player = _audioPlayer;
    if (player != null) {
      try {
        await player.stop();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _playingMessageId = null;
      _voiceLoadingId = null;
      _voicePlayerState = PlayerState.stopped;
      _playbackPosition = Duration.zero;
    });
  }

  Future<void> _toggleVoicePlayback(ChatMessage message) async {
    if (!_hasStoredAudio(message)) {
      // Ancien message vocal sans fichier stocké : lecture de la transcription.
      await _handleSpeak(message);
      return;
    }

    if (_playingMessageId == message.id) {
      final player = _audioPlayer;
      if (player == null) return;
      if (_voicePlayerState == PlayerState.playing) {
        await player.pause();
      } else {
        await player.resume();
      }
      return;
    }

    await _stopPlayback();
    if (!mounted) return;
    setState(() {
      _playingMessageId = message.id;
      _voiceLoadingId = message.id;
      _playbackPosition = Duration.zero;
      _playbackDuration = Duration(milliseconds: message.audioDurationMs ?? 0);
      _voicePlayerState = PlayerState.stopped;
    });

    try {
      final bytes = await _chatService.loadVoiceNote(message);
      if (!mounted || _playingMessageId != message.id) return;
      if (bytes == null || bytes.isEmpty) {
        throw StateError('Audio introuvable');
      }
      final player = _ensureAudioPlayer();
      if (!mounted || _playingMessageId != message.id) return;
      setState(() => _voiceLoadingId = null);
      await player.play(BytesSource(bytes));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _playingMessageId = null;
        _voiceLoadingId = null;
        _voicePlayerState = PlayerState.stopped;
      });
      _snack(AppStrings.of(context).audioPlaybackFailed);
    }
  }

  String _formatDuration(Duration duration) {
    final seconds = duration.inMilliseconds <= 0
        ? 0
        : (duration.inMilliseconds / 1000).ceil();
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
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
    final sourceLanguage = message.detectedLang;
    final canTranslate =
        sourceLanguage != strings.language &&
        message.originalText.trim().isNotEmpty;
    final showTranslation = canTranslate && _expandedTranslations.contains(key);
    final storedTranslation = message.targetLang == strings.language
        ? message.translatedText
        : null;
    final translated = _translationCache[key] ?? storedTranslation;
    final showTranscript = _expandedTranscripts.contains(message.id);
    final isVoice = message.type == MessageType.voice;
    final isCurrentAudio = _playingMessageId == message.id;
    final isPlaying =
        isCurrentAudio && _voicePlayerState == PlayerState.playing;
    final isLoadingAudio = _voiceLoadingId == message.id;
    final audioDuration = isCurrentAudio && _playbackDuration > Duration.zero
        ? _playbackDuration
        : Duration(milliseconds: message.audioDurationMs ?? 0);
    final progress = isCurrentAudio && audioDuration.inMilliseconds > 0
        ? (_playbackPosition.inMilliseconds / audioDuration.inMilliseconds)
              .clamp(0.0, 1.0)
        : 0.0;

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
                    Tooltip(
                      message: isPlaying
                          ? strings.playbackPause
                          : strings.playbackPlay,
                      child: Material(
                        color: isMine ? context.ecOnPrimary : context.ecPrimary,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => unawaited(_toggleVoicePlayback(message)),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: isLoadingAudio
                                ? Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: isMine
                                          ? context.ecPrimary
                                          : context.ecOnPrimary,
                                    ),
                                  )
                                : Icon(
                                    isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 24,
                                    color: isMine
                                        ? context.ecPrimary
                                        : context.ecOnPrimary,
                                  ),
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
                      _formatDuration(audioDuration),
                      style: TextStyle(fontSize: 12, color: fgColor),
                    ),
                  ],
                ),
                if (isCurrentAudio) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 3,
                      backgroundColor: isMine
                          ? fgColor.withValues(alpha: 0.2)
                          : context.ecSoft,
                      color: isMine ? context.ecOnPrimary : context.ecPrimary,
                    ),
                  ),
                ],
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
                      translated ?? message.originalText,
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
                ],
                if (canTranslate) ...[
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
                ],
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
                  style: TextStyle(color: fgColor, fontSize: 15, height: 1.4),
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
                      translated ?? message.originalText,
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
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    if (canTranslate) ...[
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
                    ],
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

  /// Panneau vocal : en haut le texte transcrit modifiable et son envoi en
  /// texte ; en bas l'onde réelle, la durée et l'envoi en vocal ; dessous
  /// seulement Pause/Lecture et Annuler.
  Widget _buildRecordingPanel(AppStrings strings) {
    final seconds = _localElapsed.inSeconds;
    final clock =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    final pauseLabel = _localPaused
        ? strings.playbackPlay
        : strings.playbackPause;
    final busy = _finishingLocal;

    Widget actionButton({
      required String tooltip,
      required VoidCallback? onPressed,
      required Widget child,
      bool primary = true,
      double width = 52,
    }) {
      final background = primary ? context.ecPrimary : context.ecSoft;
      final iconColor = primary ? context.ecOnPrimary : context.ecPrimary;
      return Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          label: tooltip,
          child: Material(
            color: onPressed == null
                ? background.withValues(alpha: 0.5)
                : background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: primary
                  ? BorderSide.none
                  : BorderSide(color: context.ecBorder),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: SizedBox(
                width: width,
                height: 48,
                child: IconTheme(
                  data: IconThemeData(color: iconColor),
                  child: Center(child: child),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EasyChatCard(
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          enabled: !busy,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.newline,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.4,
                            color: context.ecText,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 10,
                            ),
                            border: InputBorder.none,
                            hintText: _localLocked
                                ? strings.recordingLocked
                                : strings.transcribing,
                            hintStyle: TextStyle(
                              fontSize: 15,
                              color: context.ecMuted,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      actionButton(
                        tooltip: strings.sendAsText,
                        onPressed: busy || !_hasText
                            ? null
                            : () => unawaited(_sendLocalText()),
                        primary: false,
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.mail_outline_rounded, size: 19),
                            SizedBox(width: 2),
                            Icon(Icons.chat_bubble_outline_rounded, size: 14),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: EasyChatWaveform(
                          color: context.ecPrimary,
                          height: 30,
                          bars: _localLevels,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        clock,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: context.ecText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 8),
                      actionButton(
                        tooltip: strings.sendAsVoice,
                        width: 62,
                        onPressed: busy
                            ? null
                            : () => unawaited(_sendLocalRecording()),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.mic_none_rounded, size: 20),
                            SizedBox(width: 2),
                            Icon(Icons.send_rounded, size: 16),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Tooltip(
                    message: pauseLabel,
                    child: Semantics(
                      button: true,
                      label: pauseLabel,
                      child: EasyChatPillButton(
                        label: pauseLabel,
                        primary: false,
                        height: 46,
                        onPressed: busy
                            ? null
                            : () => unawaited(_toggleLocalPause()),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Tooltip(
                    message: strings.cancel,
                    child: Semantics(
                      button: true,
                      label: strings.cancel,
                      child: EasyChatPillButton(
                        label: strings.cancel,
                        primary: false,
                        height: 46,
                        onPressed: busy
                            ? null
                            : () =>
                                  unawaited(_finishRecording(cancelled: true)),
                      ),
                    ),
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
                    borderSide: BorderSide(
                      color: context.ecPrimary,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            if (_hasText)
              Tooltip(
                message: strings.send,
                child: Semantics(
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
              stream: _chatService.watchMessages(
                _conversationId,
                viewerId: currentUser.id,
              ),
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
                final pendingVisible = _pendingMessages
                    .where((pending) {
                      if (pending.status == _MessageSendStatus.sent &&
                          pending.sentId != null &&
                          confirmedIds.contains(pending.sentId)) {
                        return false;
                      }
                      return true;
                    })
                    .toList(growable: false);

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
