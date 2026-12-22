import 'package:flutter/material.dart';

import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/friends/friend_service.dart';
import 'package:easy_chat/features/friends/friendship.dart';
import 'package:easy_chat/features/profile/initials.dart';
import 'package:easy_chat/models/app_user.dart';

/// Centre de notifications : demandes d'amitié et dernières activités.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.viewer, this.friendService});

  final AppUser? viewer;
  final FriendService? friendService;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final FriendService _friends;

  AppUser get currentUser => widget.viewer ?? SampleData.me;

  @override
  void initState() {
    super.initState();
    _friends = widget.friendService ?? FriendService(demo: true);
  }

  AppUser _userFor(String id) {
    for (final user in SampleData.users) {
      if (user.id == id) {
        return user;
      }
    }
    return AppUser(id: id, name: id, email: '');
  }

  Future<void> _accept(Friendship request, AppUser peer) async {
    await _friends.acceptRequest(request);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Vous êtes maintenant amis avec ${peer.name}.')),
    );
  }

  Future<void> _decline(Friendship request) async {
    await _friends.declineRequest(request);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Demande refusée.')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: StreamBuilder<List<Friendship>>(
        stream: _friends.watchIncoming(currentUser.id),
        builder: (context, snapshot) {
          final requests = snapshot.data ?? <Friendship>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              Text(
                'Demandes d’ami',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              if (requests.isEmpty)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.inbox_outlined),
                    title: const Text('Aucune demande en attente'),
                    subtitle: const Text(
                      'Les demandes reçues apparaîtront ici.',
                    ),
                  ),
                )
              else
                for (final request in requests)
                  _RequestCard(
                    peer: _userFor(request.fromId),
                    message: request.introMessage,
                    onAccept: () => _accept(request, _userFor(request.fromId)),
                    onDecline: () => _decline(request),
                  ),
              const SizedBox(height: 24),
              Text('Activité', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.translate_rounded),
                  title: const Text('Traduction automatique active'),
                  subtitle: const Text(
                    'Publications et messages traduits dans votre langue.',
                  ),
                  trailing: TextButton(
                    onPressed: () =>
                        Navigator.of(context).pushNamed(AppRoutes.settings),
                    child: const Text('Réglages'),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.peer,
    required this.message,
    required this.onAccept,
    required this.onDecline,
  });

  final AppUser peer;
  final String? message;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(child: Text(initialsFor(peer.name))),
              title: Text(peer.name),
              subtitle: Text(message ?? 'Souhaite vous ajouter comme ami.'),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: onDecline, child: const Text('Refuser')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: onAccept,
                  child: const Text('Accepter'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
