import 'package:flutter/material.dart';

import 'package:easy_chat/core/mock/demo_store.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/profile/initials.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'chat_service.dart';

/// Liste des personnes avec qui discuter (recherche par nom).
/// Accès direct à la discussion, sans demande d'ami.
class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key, this.viewer});

  final AppUser? viewer;

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  String _query = '';

  AppUser get currentUser => widget.viewer ?? SampleData.me;

  List<AppUser> get _directory =>
      SampleData.users.where((user) => user.id != currentUser.id).toList();

  List<_ConversationEntry> _buildEntries(List<AppUser> directory) {
    final entries = <_ConversationEntry>[];
    for (final person in directory) {
      final pair = ChatService.pairId(currentUser.id, person.id);
      final messages =
          DemoStore.messages
              .where(
                (message) =>
                    message.conversationId == pair ||
                    message.conversationId == person.id,
              )
              .toList()
            ..sort((a, b) {
              final left =
                  a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
              final right =
                  b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
              return right.compareTo(left);
            });
      final last = messages.isEmpty ? null : messages.first;
      entries.add(_ConversationEntry(person: person, lastMessage: last));
    }
    entries.sort((a, b) {
      final aDate =
          a.lastMessage?.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate =
          b.lastMessage?.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });
    return entries;
  }

  void _openConversation(AppUser person) {
    final conversationId = ChatService.pairId(currentUser.id, person.id);
    Navigator.of(context).pushNamed(
      AppRoutes.chat,
      arguments: {
        'conversationId': conversationId,
        'peerId': person.id,
        'peerName': person.name,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final entries = _buildEntries(_directory).where((entry) {
      if (_query.trim().isEmpty) {
        return true;
      }
      final needle = _query.toLowerCase().trim();
      return entry.person.name.toLowerCase().contains(needle) ||
          entry.person.email.toLowerCase().contains(needle);
    }).toList();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'EasyChat',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontFamily: 'Georgia',
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SizedBox(
                height: 42,
                child: TextField(
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Rechercher',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    prefixIconConstraints: const BoxConstraints(minWidth: 40),
                    isDense: true,
                    filled: true,
                    fillColor: scheme.surfaceContainerHighest.withValues(
                      alpha: 0.45,
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: entries.isEmpty
                  ? Center(
                      child: Text(
                        'Aucune personne trouvée.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
                      itemCount: entries.length,
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1, indent: 76),
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final person = entry.person;
                        final last = entry.lastMessage;
                        final subtitle = last == null
                            ? 'Démarrer une discussion'
                            : (last.senderId == currentUser.id
                                  ? 'Vous : ${last.displayText}'
                                  : last.displayText);
                        return ListTile(
                          leading: CircleAvatar(
                            radius: 24,
                            backgroundColor: scheme.primaryContainer,
                            foregroundColor: scheme.onPrimaryContainer,
                            child: Text(initialsFor(person.name)),
                          ),
                          title: Text(
                            person.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          trailing: Text(
                            person.preferredLang.name.toUpperCase(),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onTap: () => _openConversation(person),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationEntry {
  const _ConversationEntry({required this.person, this.lastMessage});

  final AppUser person;
  final ChatMessage? lastMessage;
}
