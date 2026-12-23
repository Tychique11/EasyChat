import 'dart:async';

import 'package:flutter/material.dart';

import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/chat/chat_service.dart';
import 'package:easy_chat/features/profile/initials.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/theme/app_theme.dart';
import 'package:easy_chat/theme/easy_chat_chrome.dart';
import 'call_history_service.dart';

/// Historique des appels fidèle aux maquettes HTML Appels (clair & sombre).
///
/// Les entrées proviennent de Firestore (`calls/{callId}`) : plus de contacts
/// fictifs ni de statut alterné `index.isEven`.
class CallsHistoryScreen extends StatefulWidget {
  const CallsHistoryScreen({
    super.key,
    this.viewer,
    this.historyService,
  });

  final AppUser? viewer;
  final CallHistoryService? historyService;

  @override
  State<CallsHistoryScreen> createState() => _CallsHistoryScreenState();
}

class _CallsHistoryScreenState extends State<CallsHistoryScreen> {
  late CallHistoryService _history;
  Stream<List<CallHistoryEntry>>? _stream;
  bool _serviceResolved = false;

  AppUser get _viewer => widget.viewer ?? SampleData.me;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_serviceResolved) return;
    _serviceResolved = true;
    _history =
        widget.historyService ??
        maybeRead<CallHistoryService>(context) ??
        CallHistoryService();
    _stream = _history.watchHistory(_viewer);
  }

  void _retry() {
    setState(() {
      _stream = _history.watchHistory(_viewer);
    });
  }

  void _call(CallHistoryEntry entry) {
    if (entry.peerId.isEmpty) return;
    final callId = ChatService.pairId(_viewer.id, entry.peerId);
    Navigator.of(context).pushNamed(
      AppRoutes.call,
      arguments: <String, dynamic>{
        'callId': callId,
        'peerId': entry.peerId,
        'peerName': entry.peerName,
        'isCaller': true,
      },
    );
  }

  Future<void> _refresh() async {
    _retry();
    await Future<void>.delayed(const Duration(milliseconds: 350));
  }

  static String _formatTime(DateTime? date) {
    if (date == null) return '';
    final now = DateTime.now();
    final sameDay =
        date.year == now.year && date.month == now.month && date.day == now.day;
    if (sameDay) {
      return '${date.hour.toString().padLeft(2, '0')}:'
          '${date.minute.toString().padLeft(2, '0')}';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    final isYesterday =
        date.year == yesterday.year &&
        date.month == yesterday.month &&
        date.day == yesterday.day;
    if (isYesterday) return 'Hier';
    return '${date.day}/${date.month}';
  }

  @override
  Widget build(BuildContext context) {
    return EasyChatHeaderSheet(
      header: const Align(
        alignment: Alignment.centerLeft,
        child: EasyChatHeaderTitle(title: 'Appels'),
      ),
      child: StreamBuilder<List<CallHistoryEntry>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_off_rounded,
                    size: 40,
                    color: context.ecMuted,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Impossible de charger les appels.',
                    style: TextStyle(color: context.ecMuted, fontSize: 15),
                  ),
                  TextButton(
                    onPressed: _retry,
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final entries = snapshot.data ?? const <CallHistoryEntry>[];
          if (entries.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 110),
                  Center(
                    child: Text(
                      'Aucun appel pour le moment.',
                      style: TextStyle(color: context.ecMuted, fontSize: 15),
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
              itemCount: entries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final entry = entries[index];
                final statusLabel = entry.isMissed
                    ? 'Manqué'
                    : entry.isOutgoing
                    ? 'Sortant'
                    : 'Entrant';
                final time = _formatTime(entry.at);
                final subtitle = time.isEmpty
                    ? statusLabel
                    : '$statusLabel · $time';

                return RepaintBoundary(
                  child: EasyChatCard(
                    onTap: () => _call(entry),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        EasyChatAvatar(
                          label: initialsFor(entry.peerName),
                          size: 48,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.peerName,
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
                                style: TextStyle(
                                  color: entry.isMissed
                                      ? AppColors.hangUp
                                      : context.ecMuted,
                                  fontSize: 14,
                                  fontWeight: entry.isMissed
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Semantics(
                          button: true,
                          label:
                              '${AppStrings.of(context).voiceCall} ${entry.peerName}',
                          child: Material(
                            color: context.ecSurface,
                            shape: CircleBorder(
                              side: BorderSide(color: context.ecBorder),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => _call(entry),
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: Icon(
                                  entry.isOutgoing
                                      ? Icons.call_made_rounded
                                      : Icons.call_received_rounded,
                                  size: 20,
                                  color: entry.isMissed
                                      ? AppColors.hangUp
                                      : context.ecText,
                                ),
                              ),
                            ),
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
