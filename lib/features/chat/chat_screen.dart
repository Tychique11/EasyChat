import 'package:flutter/material.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:easy_chat/features/chat/chat_service.dart';

class ChatScreen extends StatefulWidget {
  final String conversationId;
  final AppUser? viewer;
  final Future<String?> Function()? onVoiceInput;
  final Future<void> Function(String text, AppLanguage lang)? onSpeak;
  final ChatService? chatService;
  final String? peerId;
  final String? peerName;

  const ChatScreen({
    super.key,
    this.conversationId = 'c1',
    this.viewer,
    this.onVoiceInput,
    this.onSpeak,
    this.chatService,
    this.peerId,
    this.peerName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final ChatService _chatService;

  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isRecording = false;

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
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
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

  Future<void> _handleVoiceInput() async {
    if (widget.onVoiceInput == null) {
      return;
    }

    setState(() {
      _isRecording = true;
    });

    final text = await widget.onVoiceInput!.call();

    if (!mounted) {
      return;
    }

    setState(() {
      _isRecording = false;
    });

    if (text == null || text.trim().isEmpty) {
      return;
    }

    final message = ChatMessage(
      id: '',
      conversationId: _conversationId,
      senderId: currentUser.id,
      senderName: currentUser.name,
      originalText: text.trim(),
      originalLang: currentUser.preferredLang,
      targetLang: currentUser.preferredLang.other,
      type: MessageType.voice,
      createdAt: DateTime.now(),
    );

    await _chatService.sendMessage(message);
    _scrollToBottom();
  }

  Future<void> _handleSpeak(ChatMessage message) async {
    if (widget.onSpeak == null) {
      return;
    }
    await widget.onSpeak!(message.displayText, message.targetLang);
  }

  Widget _buildMessageBubble(ChatMessage message) {
    final isMine = message.senderId == currentUser.id;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final bgColor = isMine ? scheme.primary : scheme.surfaceContainerHighest;
    final fgColor = isMine ? scheme.onPrimary : scheme.onSurface;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message.senderName,
              style: TextStyle(
                color: fgColor.withValues(alpha: 0.8),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              message.displayText,
              style: TextStyle(color: fgColor, fontSize: 15),
            ),
            if (message.translatedText != null &&
                message.translatedText!.trim().isNotEmpty &&
                message.translatedText!.trim() !=
                    message.originalText.trim()) ...[
              const SizedBox(height: 6),
              Text(
                'Original : ${message.originalText}',
                style: TextStyle(
                  color: fgColor.withValues(alpha: 0.72),
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (message.type == MessageType.voice)
                  Icon(
                    Icons.mic,
                    size: 16,
                    color: fgColor.withValues(alpha: 0.8),
                  ),
                const Spacer(),
                IconButton(
                  onPressed: () => _handleSpeak(message),
                  icon: Icon(
                    Icons.volume_up,
                    size: 18,
                    color: fgColor.withValues(alpha: 0.9),
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'Lire à voix haute',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_peerName),
        actions: [
          IconButton(
            tooltip: 'Appel vocal',
            onPressed: () => Navigator.of(context).pushNamed(
              AppRoutes.call,
              arguments: {
                'peerId': _peerId,
                'peerName': _peerName,
                'isCaller': true,
              },
            ),
            icon: const Icon(Icons.call_outlined),
          ),
          IconButton(
            tooltip: 'Paramètres',
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: _chatService.watchMessages(_conversationId),
              builder: (context, snapshot) {
                final messages = snapshot.data ?? const <ChatMessage>[];

                if (snapshot.connectionState == ConnectionState.waiting &&
                    messages.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (messages.isEmpty) {
                  return const Center(child: Text('Commence la discussion.'));
                }

                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _scrollToBottom();
                });

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    return _buildMessageBubble(messages[index]);
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _isRecording ? null : _handleVoiceInput,
                    icon: Icon(_isRecording ? Icons.mic_off : Icons.mic),
                    tooltip: 'Entrée vocale',
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: const InputDecoration(
                        hintText: 'Écrire un message...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _sendMessage,
                    icon: const Icon(Icons.send),
                    tooltip: 'Envoyer',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
