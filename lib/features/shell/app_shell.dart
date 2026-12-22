import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart'
    show CupertinoColors, CupertinoIcons, CupertinoTabBar;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';

/// Coque principale : Messages, Notifications, Paramètres (style Messenger).
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    this.initialIndex = 0,
    required this.messages,
    required this.notifications,
    required this.settings,
  });

  final int initialIndex;
  final Widget messages;
  final Widget notifications;
  final Widget settings;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _index;
  static const _labels = <String>['Messages', 'Notifications', 'Paramètres'];

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, _labels.length - 1);
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialIndex != widget.initialIndex) {
      _index = widget.initialIndex.clamp(0, _labels.length - 1);
    }
  }

  bool get _iOS => defaultTargetPlatform == TargetPlatform.iOS;
  void _select(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [widget.messages, widget.notifications, widget.settings],
      ),
      bottomNavigationBar: _iOS ? _buildIOSBar() : _buildAndroidBar(context),
    );
  }

  Widget _buildIOSBar() {
    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          color: CupertinoColors.systemBackground.withValues(alpha: 0.78),
          child: CupertinoTabBar(
            currentIndex: _index,
            onTap: _select,
            height: 52,
            iconSize: 24,
            backgroundColor: Colors.transparent,
            border: Border(
              top: BorderSide(
                color: CupertinoColors.separator.withValues(alpha: 0.25),
                width: 0.5,
              ),
            ),
            items: <BottomNavigationBarItem>[
              BottomNavigationBarItem(
                icon: const Icon(CupertinoIcons.chat_bubble_2),
                activeIcon: const Icon(CupertinoIcons.chat_bubble_2_fill),
                label: _labels[0],
              ),
              BottomNavigationBarItem(
                icon: const Icon(CupertinoIcons.bell),
                activeIcon: const Icon(CupertinoIcons.bell_fill),
                label: _labels[1],
              ),
              BottomNavigationBarItem(
                icon: const Icon(CupertinoIcons.gear),
                activeIcon: const Icon(CupertinoIcons.gear_solid),
                label: _labels[2],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAndroidBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return NavigationBar(
      selectedIndex: _index,
      onDestinationSelected: _select,
      height: 64,
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primaryContainer.withValues(alpha: 0.7),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      destinations: const <NavigationDestination>[
        NavigationDestination(
          icon: Icon(Icons.chat_bubble_outline_rounded, size: 22),
          selectedIcon: Icon(Icons.chat_bubble_rounded, size: 22),
          label: 'Messages',
        ),
        NavigationDestination(
          icon: Icon(Icons.notifications_none_rounded, size: 22),
          selectedIcon: Icon(Icons.notifications_rounded, size: 22),
          label: 'Notifications',
        ),
        NavigationDestination(
          icon: Icon(Icons.settings_outlined, size: 22),
          selectedIcon: Icon(Icons.settings_rounded, size: 22),
          label: 'Paramètres',
        ),
      ],
    );
  }
}
