import 'package:flutter/material.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/friends/friend_service.dart';
import 'package:easy_chat/features/friends/friendship.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:easy_chat/features/chat/chat_service.dart';

class ChatScreen extends StatefulWidget {
  final String conversationId;
  final AppUser? viewer;
  final Future<String?> Function()? onVoiceInput;
  final Future<void> Function(String text, AppLanguage lang)? onSpeak;
  final ChatService? chatService;
  final FriendService? friendService;
  final String? peerId;
  final String? peerName;

  const ChatScreen({
    super.key,
    this.conversationId = 'c1',
    this.viewer,
    this.onVoiceInput,
    this.onSpeak,
    this.chatService,
    this.friendService,
    this.peerId,
    this.peerName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final ChatService _chatService;

  final TextEditingController _messageController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _chatService = widget.chatService ?? ChatService();
  }

  bool _isSending = false;

  AppUser get currentUser => widget.viewer ?? SampleData.me;

  /// Le titre porte le nom de l'autre personne chez chaque participant.
  String get _peerName {
    final explicit = widget.peerName;
    if (explicit != null && explicit.trim().isNotEmpty) {
      return explicit;
    }
    for (final user in SampleData.users) {
      if (user.id == widget.conversationId && user.id != currentUser.id) {
        return user.name;
      }
    }
    for (final user in SampleData.users) {
      if (user.id != currentUser.id) {
        return user.name;
      }
    }
    return 'Discussion';
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage({
    required String text,
    required MessageType type,
  }) async {
    final content = text.trim();

    if (content.isEmpty || _isSending) return;

    setState(() => _isSending = true);

    final message = ChatMessage(
      id: '',
      conversationId: widget.conversationId,
      senderId: currentUser.id,
      senderName: currentUser.name,
      originalText: content,
      originalLang: currentUser.preferredLang,
      targetLang: currentUser.preferredLang.other,
      type: type,
      audioUrl: null,
      createdAt: DateTime.now(),
    );

    try {
      await _chatService.sendMessage(message);
      _messageController.clear();
      if (mounted) {
        setState(() {});
      }
    } on ChatLockedException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d’envoyer le message.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _sendVoiceMessage() async {
    if (widget.onVoiceInput == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vocal indisponible sur cette plateforme (Android/iOS requis).',
          ),
        ),
      );
      return;
    }

    try {
      final transcription = await widget.onVoiceInput!();

      if (transcription != null && transcription.trim().isNotEmpty) {
        await _sendMessage(text: transcription, type: MessageType.voice);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Impossible de récupérer le message vocal.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = currentUser.preferredLang;

    return Scaffold(
      appBar: AppBar(
        title: Text(_peerName),
        actions: [
          IconButton(
            icon: const Icon(Icons.call),
            tooltip: 'Appel traduit',
            onPressed: () {
              Navigator.of(
                context,
              ).pushNamed(AppRoutes.call, arguments: widget.conversationId);
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: Chip(label: Text(language.displayName))),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: _chatService.watchMessages(widget.conversationId),
              builder: (context, snapshot) {
                final messages =
                    snapshot.data ??
                    SampleData.messages
                        .where(
                          (message) =>
                              message.conversationId == widget.conversationId,
                        )
                        .toList();

                if (messages.isEmpty) {
                  return const Center(
                    child: Text('Aucun message pour le moment.'),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  reverse: false,
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final isMine = message.senderId == currentUser.id;

                    return _MessageBubble(
                      message: message,
                      isMine: isMine,
                      viewerLanguage: language,
                      onSpeak: widget.onSpeak,
                    );
                  },
                );
              },
            ),
          ),
          _buildFriendBanner(),
          _buildMessageInput(),
        ],
      ),
    );
  }

  /// Rappel de la règle d'or : un message avant l'amitié, puis plus rien tant
  /// que la demande n'a pas été acceptée.
  Widget _buildFriendBanner() {
    final friends = widget.friendService;
    final peerId = widget.peerId ?? widget.conversationId;
    if (friends == null || peerId == currentUser.id) {
      return const SizedBox.shrink();
    }

    return FutureBuilder<Friendship?>(
      future: friends.requestBetween(currentUser.id, peerId),
      builder: (context, snapshot) {
        final relation = snapshot.data;
        if (relation?.statusFor(currentUser.id) == FriendshipStatus.friends) {
          return const SizedBox.shrink();
        }
        final introSent = relation?.introMessage != null;
        final text = introSent
            ? 'Message d’introduction envoyé. Ajoutez $_peerName pour '
                  'continuer la conversation.'
            : 'Vous pouvez envoyer un seul message à $_peerName avant de '
                  'l’ajouter comme ami.';

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(text, style: Theme.of(context).textTheme.bodySmall),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMessageInput() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            IconButton(
              onPressed: _sendVoiceMessage,
              icon: const Icon(Icons.mic),
              tooltip: 'Message vocal',
            ),
            Expanded(
              child: TextField(
                controller: _messageController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Écrire un message...',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (text) {
                  _sendMessage(text: text, type: MessageType.text);
                },
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: _isSending
                  ? null
                  : () {
                      _sendMessage(
                        text: _messageController.text,
                        type: MessageType.text,
                      );
                    },
              icon: const Icon(Icons.send),
              tooltip: 'Envoyer',
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMine;
  final AppLanguage viewerLanguage;
  final Future<void> Function(String text, AppLanguage lang)? onSpeak;

  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.viewerLanguage,
    required this.onSpeak,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayedText = message.textFor(viewerLanguage);
    final isTranslated = viewerLanguage != message.originalLang;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isMine
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(displayedText, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isTranslated ? 'Traduit' : 'Original',
                  style: theme.textTheme.labelSmall,
                ),
                if (message.isVoice) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(),
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.play_arrow, size: 20),
                    tooltip: 'Écouter le message',
                    onPressed: onSpeak == null
                        ? null
                        : () => onSpeak!(displayedText, viewerLanguage),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
