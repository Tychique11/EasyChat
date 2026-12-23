import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/profile/initials.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:easy_chat/theme/app_theme.dart';
import 'package:easy_chat/theme/easy_chat_chrome.dart';
import 'chat_service.dart';

/// Liste des discussions fidèle aux maquettes HTML Messages (clair & sombre).
///
/// En-tête bleu/noir avec titre « Messages » + raccourcis horizontaux
/// (« Nouveau » + contacts récents), puis feuille arrondie contenant les
/// cartes de conversation. Les contacts et les derniers messages proviennent
/// de Firestore (ou de [DemoStore] uniquement en mode démonstration).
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
  bool _searching = false;
  ChatService? _service;
  Stream<List<AppUser>>? _usersStream;
  Stream<Map<String, ChatMessage>>? _lastMessagesStream;
  List<String> _lastPairs = const <String>[];

  AppUser get currentUser => widget.viewer ?? SampleData.me;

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
        maybeRead<ChatService>(context) ??
        ChatService(demo: true);
    _usersStream ??= _service!.watchUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Stream<Map<String, ChatMessage>> _lastMessagesFor(
    ChatService service,
    List<String> pairs,
  ) {
    if (_lastMessagesStream == null || !listEquals(_lastPairs, pairs)) {
      _lastPairs = List<String>.of(pairs);
      _lastMessagesStream = service.watchLastMessages(
        pairs,
        viewerId: currentUser.id,
      );
    }
    return _lastMessagesStream!;
  }

  void _retry() {
    setState(() {
      _usersStream = _service!.watchUsers();
      _lastMessagesStream = null;
      _lastPairs = const <String>[];
    });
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

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _searchController.clear();
        _query = '';
      }
    });
  }

  void _openNewConversationSheet(List<AppUser> directory) {
    final strings = AppStrings.of(context);
    final contacts = directory;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        var modalQuery = '';
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final needle = modalQuery.toLowerCase().trim();
            final filtered = needle.isEmpty
                ? contacts
                : contacts
                      .where(
                        (p) =>
                            p.name.toLowerCase().contains(needle) ||
                            p.email.toLowerCase().contains(needle),
                      )
                      .toList(growable: false);
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  16 + MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nouvelle discussion',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: ctx.ecText,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      autofocus: true,
                      onChanged: (v) => setModalState(() => modalQuery = v),
                      decoration: InputDecoration(
                        hintText: strings.search,
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: ctx.ecMuted,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (ctx, index) {
                          final person = filtered[index];
                          return EasyChatCard(
                            onTap: () {
                              Navigator.pop(ctx);
                              _openConversation(person);
                            },
                            child: Row(
                              children: [
                                EasyChatAvatar(
                                  label: initialsFor(person.name),
                                  size: 44,
                                  photoUrl: person.photoUrl,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        person.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                          color: ctx.ecText,
                                        ),
                                      ),
                                      Text(
                                        person.email,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: ctx.ecMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  static String _shortName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  static String _formatTime(DateTime? date) {
    if (date == null) return '';
    final now = DateTime.now();
    final sameDay =
        date.year == now.year && date.month == now.month && date.day == now.day;
    final yesterday = now.subtract(const Duration(days: 1));
    final isYesterday =
        date.year == yesterday.year &&
        date.month == yesterday.month &&
        date.day == yesterday.day;
    if (sameDay) {
      final hour = date.hour.toString().padLeft(2, '0');
      final minute = date.minute.toString().padLeft(2, '0');
      return '$hour:$minute';
    }
    if (isYesterday) return 'Hier';
    return '${date.day}/${date.month}';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<AppUser>>(
      stream: _usersStream,
      builder: (context, userSnapshot) {
        final allUsers = userSnapshot.data ?? const <AppUser>[];
        final directory = allUsers
            .where((user) => user.id != currentUser.id)
            .toList(growable: false);
        return _buildWithDirectory(
          context,
          directory,
          usersLoading:
              userSnapshot.connectionState == ConnectionState.waiting &&
              allUsers.isEmpty,
          usersError: userSnapshot.hasError,
        );
      },
    );
  }

  Widget _buildWithDirectory(
    BuildContext context,
    List<AppUser> directory, {
    required bool usersLoading,
    required bool usersError,
  }) {
    final strings = AppStrings.of(context);
    final pairs = directory
        .map((person) => ChatService.pairId(currentUser.id, person.id))
        .toList(growable: false);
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
    final headerFg = context.ecHeaderFg;

    return EasyChatHeaderSheet(
      headerPadding: const EdgeInsets.fromLTRB(24, 20, 24, 18),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Messages',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: headerFg,
                    letterSpacing: -0.4,
                    height: 1.15,
                  ),
                ),
              ),
              EasyChatHeaderCircleButton(
                icon: _searching ? Icons.close_rounded : Icons.search_rounded,
                tooltip: _searching ? strings.close : strings.search,
                onPressed: _toggleSearch,
              ),
            ],
          ),
          if (_searching) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 46,
              child: TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (value) => setState(() => _query = value),
                textInputAction: TextInputAction.search,
                style: TextStyle(color: context.ecText, fontSize: 15),
                decoration: InputDecoration(
                  hintText: strings.search,
                  hintStyle: TextStyle(color: context.ecMuted, fontSize: 15),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: context.ecMuted,
                  ),
                  isDense: true,
                  filled: true,
                  fillColor: context.ecSurface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(23),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(23),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(23),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 78,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: directory.take(4).length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: 18),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return _QuickContactItem(
                      label: 'Nouveau',
                      textColor: headerFg,
                      onTap: () => _openNewConversationSheet(directory),
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: context.ecSoft,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '+',
                          style: TextStyle(
                            color: context.ecOnSoft,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    );
                  }
                  final person = directory[index - 1];
                  return _QuickContactItem(
                    label: _shortName(person.name),
                    textColor: headerFg,
                    onTap: () => _openConversation(person),
                    child: EasyChatAvatar(
                      label: initialsFor(person.name),
                      size: 56,
                      photoUrl: person.photoUrl,
                      fontSize: 15,
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
      child: usersError
          ? _ErrorReload(onRetry: _retry)
          : usersLoading
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder<Map<String, ChatMessage>>(
              stream: _lastMessagesFor(service, pairs),
              initialData: const <String, ChatMessage>{},
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _ErrorReload(
                    onRetry: () {
                      setState(() {
                        _lastMessagesStream = null;
                        _lastPairs = const <String>[];
                      });
                    },
                  );
                }
                final lastByPair =
                    snapshot.data ?? const <String, ChatMessage>{};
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
                    ]..sort((a, b) {
                      final aDate =
                          a.$2?.createdAt ??
                          DateTime.fromMillisecondsSinceEpoch(0);
                      final bDate =
                          b.$2?.createdAt ??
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
                        const SizedBox(height: 80),
                        Center(
                          child: Text(
                            strings.noPersonFound,
                            style: TextStyle(
                              color: context.ecMuted,
                              fontSize: 15,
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
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                    addAutomaticKeepAlives: false,
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final (person, last) = entries[index];
                      final subtitle = last == null
                          ? strings.startConversation
                          : '${last.senderId == currentUser.id ? '${strings.you}: ' : ''}${last.displayText}';

                      return RepaintBoundary(
                        child: EasyChatCard(
                          onTap: () => _openConversation(person),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              EasyChatAvatar(
                                label: initialsFor(person.name),
                                size: 48,
                                photoUrl: person.photoUrl,
                                fontSize: 15,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      person.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        color: context.ecText,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: context.ecMuted,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                _formatTime(last?.createdAt),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.ecMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }
}

class _ErrorReload extends StatelessWidget {
  const _ErrorReload({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, size: 40, color: context.ecMuted),
          const SizedBox(height: 10),
          Text(
            'Impossible de charger les données.',
            style: TextStyle(color: context.ecMuted, fontSize: 15),
          ),
          TextButton(onPressed: onRetry, child: const Text('Réessayer')),
        ],
      ),
    );
  }
}

class _QuickContactItem extends StatelessWidget {
  const _QuickContactItem({
    required this.label,
    required this.textColor,
    required this.child,
    required this.onTap,
  });

  final String label;
  final Color textColor;
  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 58,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            child,
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(color: textColor, fontSize: 12, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }
}
