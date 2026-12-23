import 'package:flutter/material.dart';

import 'package:easy_chat/core/l10n/app_strings.dart';

/// Coque principale : Messages, Appels, Paramètres.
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

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, _tabCount - 1);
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
      body: IndexedStack(
        index: _index,
        children: [widget.messages, widget.calls, widget.settings],
      ),
      bottomNavigationBar: _buildRoundedTabBar(context, labels),
    );
  }

  Widget _buildRoundedTabBar(BuildContext context, List<String> labels) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final icons = <IconData>[
      Icons.chat_bubble_outline_rounded,
      Icons.phone_outlined,
      Icons.settings_outlined,
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List<Widget>.generate(3, (index) {
            final active = _index == index;
            final background = active
                ? const Color(0xFF2451D6)
                : dark
                ? const Color(0xFF1F2228)
                : const Color(0xFFFFFFFF);
            final foreground = active
                ? const Color(0xFFFFFFFF)
                : dark
                ? const Color(0xFFF5F6F7)
                : const Color(0xFF111827);

            return Semantics(
              button: true,
              label: labels[index],
              selected: active,
              child: InkWell(
                onTap: () => _select(index),
                customBorder: const CircleBorder(),
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: background,
                    shape: BoxShape.circle,
                    border: active
                        ? null
                        : Border.all(
                            color: dark
                                ? const Color(0xFF343840)
                                : const Color(0xFFE2E6EF),
                          ),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(icons[index], size: 22, color: foreground),
                      const SizedBox(height: 2),
                      Text(
                        labels[index],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          height: 1,
                          color: foreground,
                          fontWeight: active
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
