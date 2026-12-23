import 'package:flutter/material.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/mock/demo_store.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/profile/initials.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:easy_chat/theme/app_theme.dart';
import 'chat_service.dart';

/// Liste des discussions au format Messenger : accès direct, sans demande d'ami.
///
/// Le dernier message de chaque conversation provient d'un flux temps réel
/// unique ([ChatService.watchLastMessages]) : il reste toujours à jour et visible
/// même après l'envoi d'un nouveau message.
class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key, this.viewer, this.chatService});

  final AppUser? viewer;
  final ChatService? chatService;

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  ChatService? _service;

  AppUser get currentUser => widget.viewer ?? SampleData.me;

  List<AppUser> get _directory =>
      SampleData.users.where((user) => user.id != currentUser.id).toList();

  List<String> get _pairs => _directory
      .map((person) => ChatService.pairId(currentUser.id, person.id))
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    _service = widget.chatService;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _service ??=
        widget.chatService ??
        maybeWatch<ChatService>(context) ??
        ChatService(demo: true);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  static String _formatTime(DateTime? date) {
    if (date == null) return '';
    final now = DateTime.now();
    final sameDay =
        date.year == now.year && date.month == now.month && date.day == now.day;
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return sameDay ? '$hour:$minute' : '${date.day}/${date.month}';
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final directory = _directory;
    final pairs = _pairs;
    final needle = _query.toLowerCase().trim();
    final visible = needle.isEmpty
        ? directory
        : directory
              .where(
                (person) =>
                    person.name.toLowerCase().contains(needle) ||
                    person.email.toLowerCase().contains(needle),
              )
              .toList(growable: false);

    final service = _service!;
    final fallback = <String, ChatMessage>{};
    for (final message in DemoStore.messages) {
      if (!pairs.contains(message.conversationId)) continue;
      final current = fallback[message.conversationId];
      final currentAt =
          current?.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final nextAt =
          message.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      if (current == null || !nextAt.isBefore(currentAt)) {
        fallback[message.conversationId] = message;
      }
    }

    final dark = theme.brightness == Brightness.dark;
    final header = dark ? const Color(0xFF0E0F12) : const Color(0xFF2451D6);

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            Container(
              width: double.infinity,
              color: header,
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        'EasyChat',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontFamily: 'Georgia',
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.chat_bubble_rounded,
                        size: 20,
                        color: Color(0xFFFFFFFF),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 44,
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value),
                      textInputAction: TextInputAction.search,
                      style: TextStyle(
                        color: dark
                            ? const Color(0xFFF5F6F7)
                            : const Color(0xFF111827),
                      ),
                      decoration: InputDecoration(
                        hintText: strings.search,
                        hintStyle: TextStyle(
                          color: dark
                              ? const Color(0xFFBCC1C8)
                              : const Color(0xFF667085),
                        ),
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        prefixIconConstraints: const BoxConstraints(
                          minWidth: 42,
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: dark
                            ? const Color(0xFF1F2228)
                            : const Color(0xFFFFFFFF),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Material(
                color: scheme.surfaceContainerLowest,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(32),
                ),
                child: StreamBuilder<Map<String, ChatMessage>>(
                  stream: service.watchLastMessages(pairs),
                  initialData: fallback,
                  builder: (context, snapshot) {
                    final lastByPair = snapshot.data ?? fallback;
                    final entries =
                        <(AppUser, ChatMessage?)>[
                          for (final person in visible)
                            (
                              person,
                              lastByPair[ChatService.pairId(
                                currentUser.id,
                                person.id,
                              )],
                            ),
                        ]..sort((a, $2) {
                          final aDate =
                              a.$2?.createdAt ??
                              DateTime.fromMillisecondsSinceEpoch(0);
                          final bDate =
                              $2.$2?.createdAt ??
                              DateTime.fromMillisecondsSinceEpoch(0);
                          return bDate.compareTo(aDate);
                        });

                    if (entries.isEmpty) {
                      return RefreshIndicator(
                        onRefresh: () async {
                          setState(() {});
                          await Future<void>.delayed(
                            const Duration(milliseconds: 300),
                          );
                        },
                        child: ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(
                              child: Text(
                                strings.noPersonFound,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return RefreshIndicator(
                      onRefresh: () async {
                        setState(() {});
                        await Future<void>.delayed(
                          const Duration(milliseconds: 300),
                        );
                      },
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(8, 4, 8, 24),
                        addAutomaticKeepAlives: false,
                        itemCount: entries.length,
                        separatorBuilder: (context, index) =>
                            const Divider(height: 1, indent: 78),
                        itemBuilder: (context, index) {
                          final (person, last) = entries[index];
                          final subtitle = last == null
                              ? strings.startConversation
                              : '${last.senderId == currentUser.id ? '${strings.you}: ' : ''}${last.displayText}';
                          return RepaintBoundary(
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              leading: Stack(
                                children: [
                                  CircleAvatar(
                                    radius: 26,
                                    backgroundColor: scheme.primaryContainer,
                                    foregroundColor: scheme.onPrimaryContainer,
                                    child: Text(
                                      initialsFor(person.name),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 11,
                                      height: 11,
                                      decoration: BoxDecoration(
                                        color: AppColors.online,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: scheme.surface,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              title: Text(
                                person.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              subtitle: Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 13.5,
                                ),
                              ),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    _formatTime(last?.createdAt),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: scheme.primaryContainer.withValues(
                                        alpha: 0.6,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      person.preferredLang.shortCode,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: scheme.onPrimaryContainer,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 10,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              onTap: () => _openConversation(person),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
