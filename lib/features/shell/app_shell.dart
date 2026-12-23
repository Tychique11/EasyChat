import 'dart:async';

import 'package:flutter/material.dart';

import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/auth_service.dart';
import 'package:easy_chat/features/call/call_service.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/theme/app_theme.dart';

/// Coque principale : Messages, Appels, Paramètres.
///
/// Barre de navigation à 3 boutons ronds `64×64` (icônes seules, fidèle aux
/// maquettes HTML clair & sombre).
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    this.initialIndex = 0,
    required this.messages,
    required this.calls,
    required this.settings,
  });

  final int initialIndex;
  final Widget messages;
  final Widget calls;
  final Widget settings;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _index;
  static const _tabCount = 3;
  StreamSubscription<dynamic>? _incomingCallSub;
  String? _openedCallId;
  bool _incomingWatchStarted = false;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, _tabCount - 1);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _startIncomingCallWatch();
  }

  void _startIncomingCallWatch() {
    if (_incomingWatchStarted) return;
    final callService = maybeRead<CallService>(context);
    final auth = maybeRead<AuthService>(context);
    final userId = auth?.currentUser?.uid;
    if (callService == null || userId == null || userId.isEmpty) return;
    _incomingWatchStarted = true;
    _incomingCallSub = callService.watchIncomingCall(userId).listen((
      state,
    ) {
      if (!mounted || state == null) return;
      final callId = state.callId;
      if (callId.isEmpty || callId == _openedCallId) return;
      _openedCallId = callId;
      Navigator.of(context)
          .pushNamed(
            AppRoutes.call,
            arguments: <String, dynamic>{
              'callId': callId,
              'peerId': state.callingUserId,
              'peerName': state.callingUserName ?? 'Appel entrant',
              'isCaller': false,
            },
          )
          .whenComplete(() {
            if (_openedCallId == callId) _openedCallId = null;
          });
    }, onError: (_) {
      // Index/règles Firestore manquants : l'appel entrant passera par FCM.
    });
  }

  @override
  void dispose() {
    unawaited(_incomingCallSub?.cancel());
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialIndex != widget.initialIndex) {
      _index = widget.initialIndex.clamp(0, _tabCount - 1);
    }
  }

  void _select(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final labels = <String>['Messages', 'Appels', strings.settings];

    return Scaffold(
      backgroundColor: context.ecCanvas,
      body: IndexedStack(
        index: _index,
        children: [widget.messages, widget.calls, widget.settings],
      ),
      bottomNavigationBar: _buildRoundedTabBar(context, labels),
    );
  }

  Widget _buildRoundedTabBar(BuildContext context, List<String> labels) {
    const icons = <IconData>[
      Icons.chat_bubble_outline_rounded,
      Icons.phone_outlined,
      Icons.tune_rounded,
    ];

    return ColoredBox(
      color: context.ecCanvas,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List<Widget>.generate(_tabCount, (index) {
              final active = _index == index;
              final background = active ? context.ecPrimary : context.ecSurface;
              final foreground = active ? context.ecOnPrimary : context.ecText;

              return Padding(
                padding: EdgeInsets.only(left: index == 0 ? 0 : 28),
                child: Semantics(
                  button: true,
                  label: labels[index],
                  selected: active,
                  child: Tooltip(
                    message: labels[index],
                    child: Material(
                      color: background,
                      shape: CircleBorder(
                        side: active
                            ? BorderSide.none
                            : BorderSide(color: context.ecBorder, width: 1),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _select(index),
                        child: SizedBox(
                          width: 64,
                          height: 64,
                          child: Icon(
                            icons[index],
                            size: 24,
                            color: foreground,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
