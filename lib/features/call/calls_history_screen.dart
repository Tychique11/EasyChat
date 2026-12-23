import 'package:flutter/material.dart';

import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/chat/chat_service.dart';
import 'package:easy_chat/models/app_user.dart';

/// Historique local des appels : entrants, sortants et manqués.
///
/// La persistance Firestore reste compatible avec `calls/{callId}`. L'UI utilise
/// une liste légère et permet de rappeler immédiatement un contact.
class CallsHistoryScreen extends StatefulWidget {
  const CallsHistoryScreen({super.key, this.viewer});

  final AppUser? viewer;

  @override
  State<CallsHistoryScreen> createState() => _CallsHistoryScreenState();
}

class _CallsHistoryScreenState extends State<CallsHistoryScreen> {
  AppUser get _viewer => widget.viewer ?? SampleData.me;

  void _call(AppUser peer) {
    final callId = ChatService.pairId(_viewer.id, peer.id);
    Navigator.of(context).pushNamed(
      AppRoutes.call,
      arguments: <String, dynamic>{
        'callId': callId,
        'peerId': peer.id,
        'peerName': peer.name,
        'isCaller': true,
      },
    );
  }

  Future<void> _refresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final peers = SampleData.users
        .where((user) => user.id != _viewer.id)
        .toList(growable: false);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
              child: Text(
                'Appels',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(32),
                  ),
                ),
                child: RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    itemCount: peers.length,
                    itemBuilder: (context, index) {
                      final peer = peers[index];
                      final outgoing = index.isEven;
                      final missed = index == peers.length - 1;
                      final directionIcon = missed
                          ? Icons.call_missed_rounded
                          : outgoing
                          ? Icons.call_made_rounded
                          : Icons.call_received_rounded;
                      final directionColor = missed
                          ? theme.colorScheme.error
                          : scheme.onSurfaceVariant;

                      return RepaintBoundary(
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: scheme.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: scheme.outlineVariant,
                              width: 1,
                            ),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            leading: CircleAvatar(
                              radius: 24,
                              backgroundColor: scheme.primaryContainer,
                              foregroundColor: scheme.onPrimaryContainer,
                              child: Text(
                                peer.name
                                    .trim()
                                    .split(RegExp(r'\s+'))
                                    .take(2)
                                    .map((part) => part.isEmpty ? '' : part[0])
                                    .join()
                                    .toUpperCase(),
                              ),
                            ),
                            title: Text(
                              peer.name,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Row(
                              children: <Widget>[
                                Icon(
                                  directionIcon,
                                  size: 16,
                                  color: directionColor,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  missed
                                      ? 'Appel manqué'
                                      : outgoing
                                      ? 'Sortant'
                                      : 'Entrant',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: directionColor,
                                  ),
                                ),
                              ],
                            ),
                            trailing: IconButton.filledTonal(
                              tooltip: AppStrings.of(context).voiceCall,
                              onPressed: () => _call(peer),
                              icon: const Icon(Icons.call_rounded),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
