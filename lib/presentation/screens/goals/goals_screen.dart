import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/goal_service.dart';
import '../../providers/goal_providers.dart';
import '../../providers/settings_providers.dart';
import 'goal_detail_screen.dart';
import 'goal_editor_sheet.dart';
import 'unallocated_distribution_sheet.dart';

class GoalsScreen extends ConsumerWidget {
  final ValueChanged<int>? onNavigateTo;
  final bool isEmbeddedInShell;

  const GoalsScreen({
    Key? key,
    this.onNavigateTo,
    this.isEmbeddedInShell = false,
  }) : super(key: key);

  static const Color ink = Color(0xFF151713);
  static const Color canvas = Color(0xFFF6F7F3);
  static const Color lime = Color(0xFFB9F36B);
  static const Color muted = Color(0xFF858A80);
  static const Color border = Color(0xFFECEEE8);

  String _currencySymbol(String code) {
    switch (code.toUpperCase()) {
      case 'INR':
        return '₹';
      case 'USD':
        return '\$';
      case 'EUR':
        return '€';
      case 'GBP':
        return '£';
      case 'AED':
        return 'AED ';
      default:
        return '$code ';
    }
  }

  String _formatAmount(int minorUnits, String symbol) {
    final major = minorUnits / 100.0;
    final parts = major.toStringAsFixed(2).split('.');
    final whole = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    if (parts[1] == '00') {
      return '$symbol$whole';
    }
    return '$symbol$whole.${parts[1]}';
  }

  (Color bg, Color iconColor, IconData icon) _getGoalStyling(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('travel') || lower.contains('trip') || lower.contains('flight') || lower.contains('tour')) {
      return (const Color(0xFFE9E5FF), const Color(0xFF7565C7), Icons.flight_takeoff_rounded);
    } else if (lower.contains('mac') || lower.contains('laptop') || lower.contains('phone') || lower.contains('tech') || lower.contains('computer')) {
      return (const Color(0xFFE2EDF9), const Color(0xFF4B79A9), Icons.laptop_mac_rounded);
    } else if (lower.contains('home') || lower.contains('house') || lower.contains('rent') || lower.contains('room')) {
      return (const Color(0xFFF9EBD9), const Color(0xFFB47C3E), Icons.home_rounded);
    } else if (lower.contains('car') || lower.contains('vehicle') || lower.contains('bike') || lower.contains('auto')) {
      return (const Color(0xFFE0F4EE), const Color(0xFF2D7D64), Icons.directions_car_rounded);
    } else if (lower.contains('school') || lower.contains('study') || lower.contains('course') || lower.contains('book')) {
      return (const Color(0xFFFDE8EF), const Color(0xFFC4406B), Icons.school_rounded);
    } else if (lower.contains('health') || lower.contains('emergency') || lower.contains('med')) {
      return (const Color(0xFFFBEAEA), const Color(0xFFC24141), Icons.health_and_safety_rounded);
    }
    return (const Color(0xFFEAF5DC), const Color(0xFF547A36), Icons.flag_rounded);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsAsync = ref.watch(goalsProgressProvider);
    final unallocatedAsync = ref.watch(unallocatedGoalsBalanceProvider);
    final currencyCode = ref.watch(primaryCurrencyProvider).asData?.value ?? 'INR';
    final currencySymbol = _currencySymbol(currencyCode);

    return Scaffold(
      backgroundColor: canvas,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: goalsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator(color: ink)),
                error: (err, stack) => Center(child: Text('Error loading goals: $err')),
                data: (goals) {
                  final unallocatedBalance = unallocatedAsync.asData?.value ?? 0;

                  final totalSaved = goals.fold<int>(0, (sum, g) => sum + g.currentBalanceMinorUnits);
                  final totalTarget = goals.fold<int>(0, (sum, g) => sum + g.goal.targetAmount.minorUnits);
                  final overallProgress = totalTarget > 0 ? (totalSaved / totalTarget).clamp(0.0, 1.0) : 0.0;
                  final remaining = totalTarget > totalSaved ? totalTarget - totalSaved : 0;

                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _header(context, ref, unallocatedBalance, goals),
                        const SizedBox(height: 30),
                        _intro(),
                        const SizedBox(height: 22),
                        _summaryCard(
                          totalSaved: totalSaved,
                          totalTarget: totalTarget,
                          overallProgress: overallProgress,
                          remaining: remaining,
                          activeCount: goals.length,
                          currencySymbol: currencySymbol,
                        ),
                        const SizedBox(height: 26),
                        _sectionHeader('Your goals', '${goals.length} active'),
                        const SizedBox(height: 14),
                        if (goals.isEmpty) ...[
                          _emptyGoalsCard(context),
                        ] else ...[
                          for (int i = 0; i < goals.length; i++) ...[
                            if (i > 0) const SizedBox(height: 13),
                            _goalCard(context, goals[i], currencySymbol),
                          ],
                        ],
                        const SizedBox(height: 24),
                        _reserveCard(context, unallocatedBalance, goals, currencySymbol),
                        const SizedBox(height: 24),
                        _allocationInfo(),
                        const SizedBox(height: 22),
                        _createButton(context),
                      ],
                    ),
                  );
                },
              ),
            ),
            if (!isEmbeddedInShell) _bottomNav(),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, WidgetRef ref, int unallocatedBalance, List<GoalProgress> goals) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: ink,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.grid_view_rounded, color: lime, size: 21),
        ),
        const SizedBox(width: 10),
        const Text(
          'alloc',
          style: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.2,
            color: ink,
          ),
        ),
        const Spacer(),
        _iconButton(
          Icons.more_horiz_rounded,
          onTap: () {
            _showOptionsSheet(context, unallocatedBalance, goals);
          },
        ),
      ],
    );
  }

  void _showOptionsSheet(BuildContext context, int unallocatedBalance, List<GoalProgress> goals) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Goal Options',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.add_rounded, color: ink),
                  title: const Text('Create New Goal', style: TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openCreateGoal(context);
                  },
                ),
                if (unallocatedBalance > 0 && goals.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.savings_rounded, color: Color(0xFF547A36)),
                    title: const Text('Distribute Goal Reserve', style: TextStyle(fontWeight: FontWeight.w700)),
                    onTap: () {
                      Navigator.pop(ctx);
                      _openDistributeSheet(context, unallocatedBalance, goals);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openCreateGoal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const GoalEditorSheet(),
    );
  }

  void _openDistributeSheet(BuildContext context, int unallocatedBalance, List<GoalProgress> goals) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => UnallocatedDistributionSheet(
        initialUnallocatedBalance: unallocatedBalance,
        goals: goals,
      ),
    );
  }

  Widget _intro() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Your goals',
          style: TextStyle(
            fontSize: 31,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.2,
            color: ink,
          ),
        ),
        SizedBox(height: 7),
        Text(
          'Give your future plans a place in your budget.',
          style: TextStyle(fontSize: 14, color: muted),
        ),
      ],
    );
  }

  Widget _summaryCard({
    required int totalSaved,
    required int totalTarget,
    required double overallProgress,
    required int remaining,
    required int activeCount,
    required String currencySymbol,
  }) {
    final percent = (overallProgress * 100).round();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(
        color: ink,
        borderRadius: BorderRadius.circular(25),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'TOTAL GOAL SAVINGS',
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$activeCount active ${activeCount == 1 ? 'goal' : 'goals'}',
                  style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Text(
            _formatAmount(totalSaved, currencySymbol),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 34,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.3,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'of ${_formatAmount(totalTarget, currencySymbol)} total targets',
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: overallProgress,
              minHeight: 7,
              backgroundColor: const Color(0xFF41443D),
              valueColor: const AlwaysStoppedAnimation<Color>(lime),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$percent% saved',
                style: const TextStyle(color: lime, fontSize: 11, fontWeight: FontWeight.w700),
              ),
              Text(
                '${_formatAmount(remaining, currencySymbol)} remaining',
                style: const TextStyle(color: Colors.white60, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, String trailing) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: ink,
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        Text(
          trailing,
          style: const TextStyle(
            color: muted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _emptyGoalsCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F3EE),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.flag_rounded, color: ink, size: 26),
          ),
          const SizedBox(height: 14),
          const Text(
            'No goals yet',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink),
          ),
          const SizedBox(height: 6),
          const Text(
            'Create your first savings goal and assign allocation to start saving.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: muted, height: 1.4),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: () => _openCreateGoal(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add your first goal', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            style: ElevatedButton.styleFrom(
              backgroundColor: ink,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _goalCard(BuildContext context, GoalProgress gp, String currencySymbol) {
    final style = _getGoalStyling(gp.goal.name);
    final deadlineStr = gp.goal.deadline != null
        ? DateFormat('dd MMM yyyy').format(gp.goal.deadline!)
        : 'Ongoing';
    final progress = gp.progressRatio;
    final percent = (progress * 100).round();
    final allocationPercent = (gp.goal.allocationBasisPoints / 100).toStringAsFixed(0);

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          GoalDetailScreen.route(goalId: gp.goal.id, initialGoal: gp.goal),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(21),
          border: Border.all(color: border),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: style.$1,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(style.$3, color: style.$2, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        gp.goal.name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: ink,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Allocation: $allocationPercent%',
                        style: const TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => GoalEditorSheet(existingGoal: gp.goal),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    child: const Icon(Icons.more_horiz_rounded, color: muted, size: 22),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _formatAmount(gp.currentBalanceMinorUnits, currencySymbol),
                  style: const TextStyle(
                    color: ink,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                  ),
                ),
                const SizedBox(width: 5),
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    '/ ${_formatAmount(gp.goal.targetAmount.minorUnits, currencySymbol)}',
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                ),
                const Spacer(),
                Text(
                  '$percent%',
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: const Color(0xFFF0F1ED),
                valueColor: const AlwaysStoppedAnimation<Color>(ink),
              ),
            ),
            const SizedBox(height: 13),
            Row(
              children: [
                const Icon(Icons.flag_outlined, size: 14, color: muted),
                const SizedBox(width: 5),
                Text(
                  'Target: $deadlineStr',
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
                const Spacer(),
                const Text(
                  'View details',
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(width: 3),
                const Icon(Icons.arrow_forward_rounded, size: 13, color: ink),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _reserveCard(BuildContext context, int unallocatedBalance, List<GoalProgress> goals, String currencySymbol) {
    return GestureDetector(
      onTap: (unallocatedBalance > 0 && goals.isNotEmpty)
          ? () => _openDistributeSheet(context, unallocatedBalance, goals)
          : null,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF4DE),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.8),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(Icons.savings_outlined, color: Color(0xFF547A36), size: 23),
            ),
            const SizedBox(width: 13),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Goal Reserve',
                    style: TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Unassigned goal funds',
                    style: TextStyle(color: Color(0xFF64745A), fontSize: 11),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _formatAmount(unallocatedBalance, currencySymbol),
                  style: const TextStyle(
                    color: ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  (unallocatedBalance > 0 && goals.isNotEmpty) ? 'Tap to distribute' : 'Available',
                  style: TextStyle(
                    color: (unallocatedBalance > 0 && goals.isNotEmpty)
                        ? const Color(0xFF3B6E22)
                        : const Color(0xFF64745A),
                    fontSize: 10,
                    fontWeight: (unallocatedBalance > 0 && goals.isNotEmpty) ? FontWeight.w700 : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _allocationInfo() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: border),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.account_tree_outlined, color: ink, size: 20),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your goals, your allocation',
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'A portion of your income can go toward goals. Each goal can have its own internal allocation percentages.',
                  style: TextStyle(
                    color: muted,
                    height: 1.5,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _createButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton.icon(
        onPressed: () => _openCreateGoal(context),
        icon: const Icon(Icons.add_rounded, size: 20),
        label: const Text(
          'Create a goal',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: ink,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
        ),
      ),
    );
  }

  Widget _iconButton(IconData icon, {VoidCallback? onTap}) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: border),
          ),
          child: Icon(icon, color: ink, size: 21),
        ),
      ),
    );
  }

  Widget _bottomNav() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _navItem(Icons.home_rounded, 'Home', 0),
          _navItem(Icons.receipt_long_rounded, 'Activity', 1),
          _navItem(Icons.pie_chart_rounded, 'Buckets', 2),
          _navItem(Icons.flag_rounded, 'Goals', 3, active: true),
          _navItem(Icons.person_rounded, 'Profile', 4),
        ],
      ),
    );
  }

  Widget _navItem(IconData icon, String label, int index, {bool active = false}) {
    return GestureDetector(
      onTap: onNavigateTo != null ? () => onNavigateTo!(index) : null,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 21, color: active ? ink : muted),
          const SizedBox(height: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: active ? FontWeight.w800 : FontWeight.w500,
              color: active ? ink : muted,
            ),
          ),
        ],
      ),
    );
  }
}
