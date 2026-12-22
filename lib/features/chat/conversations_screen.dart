import 'package:flutter/material.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/mock/demo_store.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/friends/friend_service.dart';
import 'package:easy_chat/features/friends/friendship.dart';
import 'package:easy_chat/features/profile/initials.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/models/chat_message.dart';

import 'chat_service.dart';

/// Liste des conversations 1:1, avec recherche par nom et demande d'amitié.
///
/// Le fil d'actualité est un autre écran : ici on ne voit que des personnes et
/// le dernier message échangé avec chacune, comme dans une messagerie.
class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({
    super.key,
    this.viewer,
    this.friendService,
    this.chatService,
  });

  final AppUser? viewer;
  final FriendService? friendService;
  final ChatService? chatService;

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  late final FriendService _friends;
  late final ChatService _chat;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  AppUser get currentUser => widget.viewer ?? SampleData.me;

  @override
  void initState() {
    super.initState();
    _friends = widget.friendService ?? FriendService(demo: true);
    _chat = widget.chatService ?? ChatService(demo: true);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<AppUser> get _people {
    final query = _query.trim().toLowerCase();
    return SampleData.users
        .where((user) => user.id != currentUser.id)
        .where(
          (user) =>
              query.isEmpty ||
              user.name.toLowerCase().contains(query) ||
              user.email.toLowerCase().contains(query),
        )
        .toList();
  }

  ChatMessage? _lastMessageWith(AppUser peer) {
    final messages = DemoStore.messages
        .where(
          (message) =>
              message.conversationId == peer.id &&
              (message.senderId == currentUser.id ||
                  message.senderId == peer.id),
        )
        .toList();
    return messages.isEmpty ? null : messages.last;
  }

  Future<void> _openPeer(AppUser peer, FriendshipStatus status) async {
    if (status == FriendshipStatus.friends) {
      if (!mounted) return;
      Navigator.of(context).pushNamed(
        AppRoutes.chat,
        arguments: <String, dynamic>{
          'conversationId': peer.id,
          'peerId': peer.id,
          'peerName': peer.name,
        },
      );
      return;
    }

    if (status == FriendshipStatus.pendingSent) {
      _notice('Demande déjà envoyée à ${peer.name}.');
      return;
    }

    if (status == FriendshipStatus.pendingReceived) {
      _notice(
        '${peer.name} vous a envoyé une demande : acceptez-la dans les notifications.',
      );
      return;
    }

    final intro = await _askIntroMessage(peer);
    if (intro == null || intro.trim().isEmpty || !mounted) {
      return;
    }

    try {
      await _friends.sendRequest(
        from: currentUser,
        to: peer,
        introMessage: intro,
      );
      await _chat.sendMessage(
        ChatMessage(
          id: '',
          conversationId: peer.id,
          senderId: currentUser.id,
          senderName: currentUser.name,
          originalText: intro.trim(),
          originalLang: currentUser.preferredLang,
          targetLang: peer.preferredLang,
          createdAt: DateTime.now(),
        ),
        intro: true,
      );
      if (mounted) {
        setState(() {});
        _notice(
          'Demande envoyée. Un seul message est autorisé avant l’amitié.',
        );
      }
    } on ChatLockedException catch (error) {
      _notice(error.message);
    } catch (_) {
      _notice('Impossible d’envoyer la demande pour le moment.');
    }
  }

  Future<String?> _askIntroMessage(AppUser peer) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Écrire à ${peer.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Vous pouvez envoyer un seul message avant que ${peer.name} '
              'n’accepte votre demande d’ami.',
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Votre message d’introduction…',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Envoyer'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages'),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none_rounded),
            tooltip: 'Notifications',
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.notifications),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Rechercher une personne…',
                prefixIcon: const Icon(Icons.search_rounded),
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'Effacer',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Friendship>>(
              stream: _friends.watchFriendships(currentUser.id),
              builder: (context, snapshot) {
                final statuses = <String, FriendshipStatus>{
                  for (final friendship in snapshot.data ?? <Friendship>[])
                    friendship.peerIdOf(currentUser.id): friendship.statusFor(
                      currentUser.id,
                    ),
                };

                final people = _people;
                if (people.isEmpty) {
                  return Center(
                    child: Text(
                      _query.isEmpty
                          ? 'Aucune conversation pour le moment.'
                          : 'Aucune personne trouvée pour « $_query ».',
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  itemCount: people.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final peer = people[index];
                    final status = statuses[peer.id] ?? FriendshipStatus.none;
                    return _ConversationTile(
                      user: peer,
                      viewer: currentUser,
                      lastMessage: _lastMessageWith(peer),
                      status: status,
                      onTap: () => _openPeer(peer, status),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.user,
    required this.viewer,
    required this.lastMessage,
    required this.status,
    required this.onTap,
  });

  final AppUser user;
  final AppUser viewer;
  final ChatMessage? lastMessage;
  final FriendshipStatus status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final subtitle = switch (status) {
      FriendshipStatus.friends =>
        lastMessage?.textFor(viewer.preferredLang) ??
            'Commencer une conversation',
      FriendshipStatus.pendingSent => 'Demande envoyée · en attente',
      FriendshipStatus.pendingReceived => 'Demande reçue · à accepter',
      FriendshipStatus.none => 'Ajoutez ${user.name} pour discuter',
    };

    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(child: Text(initialsFor(user.name))),
        title: Text(
          user.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Chip(
              label: Text(status.label, style: const TextStyle(fontSize: 10)),
              visualDensity: VisualDensity.compact,
              backgroundColor: status == FriendshipStatus.friends
                  ? scheme.primaryContainer
                  : scheme.surfaceContainerHighest,
            ),
            Text(
              user.preferredLang.shortCode,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}
