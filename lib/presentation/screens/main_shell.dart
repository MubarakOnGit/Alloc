import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'categories/categories_detailed_screen.dart';
import 'dashboard/dashboard_screen.dart';
import 'goals/goals_screen.dart';
import 'settings/settings_screen.dart';
import 'transactions/transactions_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  final int initialIndex;

  const MainShell({Key? key, this.initialIndex = 0}) : super(key: key);

  @override
  ConsumerState<MainShell> createState() => MainShellState();

  static MainShellState? of(BuildContext context) {
    return context.findAncestorStateOfType<MainShellState>();
  }

  static void switchToTab(
    BuildContext context,
    int index, {
    void Function(int)? onNavigateTo,
  }) {
    if (onNavigateTo != null) {
      onNavigateTo(index);
      return;
    }
    final shell = of(context);
    if (shell != null) {
      shell.setTab(index);
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => MainShell(initialIndex: index)),
      (route) => false,
    );
  }
}

class MainShellState extends ConsumerState<MainShell> {
  late int _currentIndex;

  static const Color ink = Color(0xFF101110);
  static const Color muted = Color(0xFF92958F);
  static const Color lime = Color(0xFFB9F36B);

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  void setTab(int index) {
    if (index >= 0 && index <= 4 && _currentIndex != index) {
      setState(() => _currentIndex = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F4),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          DashboardScreen(
            onNavigateTo: setTab,
            isEmbeddedInShell: true,
          ),
          TransactionsScreen(
            onNavigateTo: setTab,
            isEmbeddedInShell: true,
          ),
          CategoriesDetailedScreen(
            onNavigateTo: setTab,
            isEmbeddedInShell: true,
          ),
          GoalsScreen(
            onNavigateTo: setTab,
            isEmbeddedInShell: true,
          ),
          SettingsScreen(
            onNavigateTo: setTab,
            isEmbeddedInShell: true,
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }

  Widget _buildBottomNavigation() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Color(0xFFECEEE9), width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(
                index: 0,
                selectedIcon: Icons.home_rounded,
                unselectedIcon: Icons.home_outlined,
                label: 'Home',
              ),
              _buildNavItem(
                index: 1,
                selectedIcon: Icons.receipt_long_rounded,
                unselectedIcon: Icons.receipt_long_outlined,
                label: 'Activity',
              ),
              _buildNavItem(
                index: 2,
                selectedIcon: Icons.pie_chart_rounded,
                unselectedIcon: Icons.pie_chart_outline_rounded,
                label: 'Buckets',
              ),
              _buildNavItem(
                index: 3,
                selectedIcon: Icons.flag_rounded,
                unselectedIcon: Icons.flag_outlined,
                label: 'Goals',
              ),
              _buildNavItem(
                index: 4,
                selectedIcon: Icons.person_rounded,
                unselectedIcon: Icons.person_outline_rounded,
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData selectedIcon,
    required IconData unselectedIcon,
    required String label,
  }) {
    final active = _currentIndex == index;
    final color = active ? ink : muted;

    return GestureDetector(
      onTap: () => setTab(index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              active ? selectedIcon : unselectedIcon,
              color: color,
              size: 22,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: color,
                fontWeight: active ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
