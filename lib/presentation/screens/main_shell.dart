import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import 'dashboard/dashboard_screen.dart';
import 'goals/goals_screen.dart';
import 'statistics/statistics_screen.dart';
import 'transactions/transactions_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({Key? key}) : super(key: key);

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _currentIndex = 0;

  List<Widget> get _screens => [
    DashboardScreen(onNavigateTo: _onTab),
    const TransactionsScreen(),
    const GoalsScreen(),
    const StatisticsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: _screens[_currentIndex],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: _buildFloatingNav(context),
        ),
      ),
    );
  }

  Widget _buildFloatingNav(BuildContext context) {
    return Container(
      height: 64,
      decoration: BoxDecoration(
        color: context.appColors.surfaceElevated.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: context.appColors.border.withValues(alpha: 0.5), width: 0.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: _glassFilter(),
          child: Material(
            color: Colors.transparent,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _NavItem(
                  icon: Icons.home_rounded,
                  selectedIcon: Icons.home_rounded,
                  label: 'Home',
                  index: 0,
                  current: _currentIndex,
                  onTap: _onTab,
                ),
                _NavItem(
                  icon: Icons.receipt_long_outlined,
                  selectedIcon: Icons.receipt_long_rounded,
                  label: 'Transactions',
                  index: 1,
                  current: _currentIndex,
                  onTap: _onTab,
                ),
                _NavItem(
                  icon: Icons.savings_outlined,
                  selectedIcon: Icons.savings_rounded,
                  label: 'Goals',
                  index: 2,
                  current: _currentIndex,
                  onTap: _onTab,
                ),
                _NavItem(
                  icon: Icons.insights_outlined,
                  selectedIcon: Icons.insights_rounded,
                  label: 'Stats',
                  index: 3,
                  current: _currentIndex,
                  onTap: _onTab,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Helper for backdrop filter
  ui.ImageFilter _glassFilter() => ui.ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0);

  void _onTab(int index) => setState(() => _currentIndex = index);
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final int index;
  final int current;
  final void Function(int) onTap;

  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.index,
    required this.current,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final selected = index == current;
    final color = selected
        ? Colors.white
        : context.appColors.textSecondary;

    return InkWell(
      onTap: () => onTap(index),
      borderRadius: BorderRadius.circular(32),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: selected
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.transparent,
          shape: BoxShape.circle,
          border: selected
              ? Border.all(color: Colors.white.withValues(alpha: 0.2), width: 1)
              : Border.all(color: Colors.transparent, width: 1),
        ),
        alignment: Alignment.center,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Icon(
            selected ? selectedIcon : icon,
            key: ValueKey(selected),
            size: 22,
            color: color,
          ),
        ),
      ),
    );
  }
}
