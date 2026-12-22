import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart'
    show CupertinoColors, CupertinoIcons, CupertinoTabBar;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';

/// Coque principale à trois onglets : Accueil, Messages, Notifications.
///
/// iOS utilise une barre translucide façon « liquid glass » et des icônes
/// Cupertino ; Android utilise une `NavigationBar` Material 3 à icônes
/// contourées, comme les messageries modernes.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    this.initialIndex = 0,
    required this.home,
    required this.messages,
    required this.notifications,
  });

  final int initialIndex;
  final Widget home;
  final Widget messages;
  final Widget notifications;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _index;

  static const _labels = <String>['Accueil', 'Messages', 'Notifications'];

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
        children: [widget.home, widget.messages, widget.notifications],
      ),
      bottomNavigationBar: _iOS ? _buildIOSBar() : _buildAndroidBar(context),
    );
  }

  Widget _buildIOSBar() {
    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          color: CupertinoColors.systemBackground.withValues(alpha: 0.72),
          child: CupertinoTabBar(
            currentIndex: _index,
            onTap: _select,
            backgroundColor: Colors.transparent,
            border: Border(
              top: BorderSide(
                color: CupertinoColors.separator.withValues(alpha: 0.35),
                width: 0.5,
              ),
            ),
            items: <BottomNavigationBarItem>[
              BottomNavigationBarItem(
                icon: const Icon(CupertinoIcons.house),
                activeIcon: const Icon(CupertinoIcons.house_fill),
                label: _labels[0],
              ),
              BottomNavigationBarItem(
                icon: const Icon(CupertinoIcons.chat_bubble),
                activeIcon: const Icon(CupertinoIcons.chat_bubble_fill),
                label: _labels[1],
              ),
              BottomNavigationBarItem(
                icon: const Icon(CupertinoIcons.bell),
                activeIcon: const Icon(CupertinoIcons.bell_fill),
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
      backgroundColor: scheme.surfaceContainer,
      labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
      destinations: const <NavigationDestination>[
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'Accueil',
        ),
        NavigationDestination(
          icon: Icon(Icons.chat_bubble_outline_rounded),
          selectedIcon: Icon(Icons.chat_bubble_rounded),
          label: 'Messages',
        ),
        NavigationDestination(
          icon: Icon(Icons.notifications_none_rounded),
          selectedIcon: Icon(Icons.notifications_rounded),
          label: 'Notifications',
        ),
      ],
    );
  }
}
