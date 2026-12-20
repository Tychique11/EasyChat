import 'package:flutter/material.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/models/chat_message.dart';

class ConversationsScreen extends StatelessWidget {
  final AppUser? viewer;

  const ConversationsScreen({super.key, this.viewer});

  @override
  Widget build(BuildContext context) {
    final currentUser = viewer ?? SampleData.me;

    final users = SampleData.users
        .where((user) => user.id != currentUser.id)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Messages'), centerTitle: false),
      body: users.isEmpty
          ? const Center(child: Text('Aucune conversation pour le moment.'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: users.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final user = users[index];

                final userMessages = SampleData.messages
                    .where((message) => message.senderId == user.id)
                    .toList();

                final lastMessage = userMessages.isNotEmpty
                    ? userMessages.last
                    : null;

                return _ConversationTile(
                  user: user,
                  lastMessage: lastMessage,
                  viewer: currentUser,
                  onTap: () {
                    Navigator.of(
                      context,
                    ).pushNamed(AppRoutes.chat, arguments: user.id);
                  },
                );
              },
            ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final AppUser user;
  final ChatMessage? lastMessage;
  final AppUser viewer;
  final VoidCallback onTap;

  const _ConversationTile({
    required this.user,
    required this.lastMessage,
    required this.viewer,
    required this.onTap,
  });

  String get initials {
    final parts = user.name.trim().split(RegExp(r'\s+'));

    if (parts.length == 1) {
      return parts.first.isNotEmpty ? parts.first[0].toUpperCase() : '?';
    }

    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final language = user.preferredLang == AppLanguage.fr ? 'FR' : 'EN';

    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(child: Text(initials)),
        title: Text(
          user.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          lastMessage?.textFor(viewer.preferredLang) ??
              'Commencer une conversation',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(language, style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
