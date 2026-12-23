import 'package:flutter/material.dart';

import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/chat/chat_service.dart';
import 'package:easy_chat/features/profile/initials.dart';
import 'package:easy_chat/models/app_user.dart';
import 'package:easy_chat/theme/app_theme.dart';
import 'package:easy_chat/theme/easy_chat_chrome.dart';

/// Historique des appels fidèle aux maquettes HTML Appels (clair & sombre).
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
    final peers = SampleData.users
        .where((user) => user.id != _viewer.id)
        .toList(growable: false);

    return EasyChatHeaderSheet(
      header: const Align(
        alignment: Alignment.centerLeft,
        child: EasyChatHeaderTitle(title: 'Appels'),
      ),
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
          itemCount: peers.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final peer = peers[index];
            final outgoing = index.isEven;
            final missed = index == peers.length - 1;
            final statusLabel = missed
                ? 'Manqué'
                : outgoing
                ? 'Sortant'
                : 'Entrant';

            return RepaintBoundary(
              child: EasyChatCard(
                onTap: () => _call(peer),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    EasyChatAvatar(
                      label: initialsFor(peer.name),
                      size: 48,
                      photoUrl: peer.photoUrl,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            peer.name,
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
                            statusLabel,
                            style: TextStyle(
                              color: context.ecMuted,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Semantics(
                      button: true,
                      label:
                          '${AppStrings.of(context).voiceCall} ${peer.name}',
                      child: Material(
                        color: context.ecSurface,
                        shape: CircleBorder(
                          side: BorderSide(color: context.ecBorder),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _call(peer),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Icon(
                              Icons.phone_outlined,
                              size: 20,
                              color: context.ecText,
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
      ),
    );
  }
}
