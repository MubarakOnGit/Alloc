import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/goal.dart';
import '../../../core/services/goal_service.dart';
import '../../../core/services/transaction_service.dart';
import '../../providers/goal_providers.dart';
import '../../providers/settings_providers.dart';
import '../../providers/transaction_providers.dart';
import '../entry/transfer/transfer_screen.dart';
import '../transactions/transaction_detail_sheet.dart';
import 'goal_editor_sheet.dart';
import 'unallocated_distribution_sheet.dart';

class GoalDetailScreen extends ConsumerStatefulWidget {
  final String goalId;
  final Goal? initialGoal;

  const GoalDetailScreen({
    super.key,
    required this.goalId,
    this.initialGoal,
  });

  static Route<void> route({
    required String goalId,
    Goal? initialGoal,
  }) {
    return MaterialPageRoute(
      builder: (_) => GoalDetailScreen(
        goalId: goalId,
        initialGoal: initialGoal,
      ),
    );
  }

  @override
  ConsumerState<GoalDetailScreen> createState() => _GoalDetailScreenState();
}

class _GoalDetailScreenState extends ConsumerState<GoalDetailScreen> {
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

  (Color bg, Color iconColor, IconData icon, String subtitle) _getGoalStyling(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('travel') || lower.contains('trip') || lower.contains('flight') || lower.contains('tour')) {
      return (const Color(0xFFE9E5FF), const Color(0xFF7565C7), Icons.flight_takeoff_rounded, 'Travel & experiences');
    } else if (lower.contains('mac') || lower.contains('laptop') || lower.contains('phone') || lower.contains('tech') || lower.contains('computer')) {
      return (const Color(0xFFE2EDF9), const Color(0xFF4B79A9), Icons.laptop_mac_rounded, 'Personal technology');
    } else if (lower.contains('home') || lower.contains('house') || lower.contains('rent') || lower.contains('room')) {
      return (const Color(0xFFF9EBD9), const Color(0xFFB47C3E), Icons.home_rounded, 'Future home essentials');
    } else if (lower.contains('car') || lower.contains('vehicle') || lower.contains('bike') || lower.contains('auto')) {
      return (const Color(0xFFE0F4EE), const Color(0xFF2D7D64), Icons.directions_car_rounded, 'Vehicle & commute');
    } else if (lower.contains('school') || lower.contains('study') || lower.contains('course') || lower.contains('book')) {
      return (const Color(0xFFFDE8EF), const Color(0xFFC4406B), Icons.school_rounded, 'Education & growth');
    } else if (lower.contains('health') || lower.contains('emergency') || lower.contains('med')) {
      return (const Color(0xFFFBEAEA), const Color(0xFFC24141), Icons.health_and_safety_rounded, 'Emergency & wellness');
    }
    return (const Color(0xFFEAF5DC), const Color(0xFF547A36), Icons.flag_rounded, 'Long term target');
  }

  @override
  Widget build(BuildContext context) {
    final goalsAsync = ref.watch(goalsProgressProvider);
    final unallocatedAsync = ref.watch(unallocatedGoalsBalanceProvider);
    final currencyCode = ref.watch(primaryCurrencyProvider).asData?.value ?? 'INR';
    final currencySymbol = _currencySymbol(currencyCode);
    final history = ref.watch(transactionHistoryProvider).value ?? [];

    final goals = goalsAsync.asData?.value ?? [];
    GoalProgress? currentProgress;
    for (final gp in goals) {
      if (gp.goal.id == widget.goalId) {
        currentProgress = gp;
        break;
      }
    }

    // Fallback to initial goal if available while loading
    final goal = currentProgress?.goal ?? widget.initialGoal;
    if (goal == null) {
      return Scaffold(
        backgroundColor: canvas,
        body: const Center(child: CircularProgressIndicator(color: ink)),
      );
    }

    final balanceMinorUnits = currentProgress?.currentBalanceMinorUnits ?? 0;
    final targetMinorUnits = goal.targetAmount.minorUnits;
    final progress = targetMinorUnits > 0 ? (balanceMinorUnits / targetMinorUnits).clamp(0.0, 1.0) : 0.0;
    final percent = (progress * 100).round();
    final remaining = targetMinorUnits > balanceMinorUnits ? targetMinorUnits - balanceMinorUnits : 0;
    final unallocatedBalance = unallocatedAsync.asData?.value ?? 0;

    // Filter transactions for this goal account
    final goalTransactions = history.where((tx) {
      final src = tx.sourceName ?? '';
      final dst = tx.destinationName ?? '';
      return src.contains(goal.name) || dst.contains(goal.name);
    }).toList();

    final style = _getGoalStyling(goal.name);
    final deadlineStr = goal.deadline != null
        ? DateFormat('dd MMM yyyy').format(goal.deadline!)
        : 'Flexible';

    // Calculate monthly target if deadline is set
    String monthlyTargetStr = 'Flexible';
    if (goal.deadline != null) {
      final now = DateTime.now();
      final months = ((goal.deadline!.year - now.year) * 12 + goal.deadline!.month - now.month).clamp(1, 120);
      final monthlyMinor = remaining ~/ months;
      monthlyTargetStr = _formatAmount(monthlyMinor, currencySymbol);
    }

    return Scaffold(
      backgroundColor: canvas,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _topBar(context, goal, unallocatedBalance, goals),
                    const SizedBox(height: 25),
                    _goalHeader(goal, style, deadlineStr),
                    const SizedBox(height: 23),
                    _progressCard(
                      savedMinor: balanceMinorUnits,
                      targetMinor: targetMinorUnits,
                      progress: progress,
                      percent: percent,
                      remainingMinor: remaining,
                      deadlineStr: deadlineStr,
                      monthlyTargetStr: monthlyTargetStr,
                      currencySymbol: currencySymbol,
                    ),
                    const SizedBox(height: 26),
                    _sectionTitle(
                      'Goal allocation',
                      'Edit',
                      onAction: () => _openEditGoal(context, goal),
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'How this goal divides its saved money',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    _allocationCard(goal, balanceMinorUnits, currencySymbol),
                    const SizedBox(height: 22),
                    _reserveCard(context, unallocatedBalance, goals, currencySymbol),
                    const SizedBox(height: 25),
                    _sectionTitle('Recent activity', goalTransactions.isNotEmpty ? 'See all' : ''),
                    const SizedBox(height: 14),
                    if (goalTransactions.isEmpty) ...[
                      _emptyActivity(),
                    ] else ...[
                      for (final tx in goalTransactions.take(5))
                        _activityItem(context, tx, goal.name, currencySymbol),
                    ],
                    const SizedBox(height: 20),
                    _footerActions(context, goal),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context, Goal goal, int unallocatedBalance, List<GoalProgress> goals) {
    return Row(
      children: [
        _roundIcon(
          Icons.arrow_back_rounded,
          onTap: () => Navigator.maybePop(context),
        ),
        const Spacer(),
        const Text(
          'GOAL DETAILS',
          style: TextStyle(
            fontSize: 11,
            color: muted,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
          ),
        ),
        const Spacer(),
        _roundIcon(
          Icons.more_horiz_rounded,
          onTap: () => _showOptionsSheet(context, goal, unallocatedBalance, goals),
        ),
      ],
    );
  }

  void _showOptionsSheet(BuildContext context, Goal goal, int unallocatedBalance, List<GoalProgress> goals) {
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
                Text(
                  goal.name,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ink),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.edit_rounded, color: ink),
                  title: const Text('Edit Goal Details', style: TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openEditGoal(context, goal);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.add_circle_outline_rounded, color: ink),
                  title: const Text('Add Funds to Goal', style: TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openAddFunds(context, goal);
                  },
                ),
                if (unallocatedBalance > 0 && goals.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFF547A36)),
                    title: const Text('Distribute from Reserve', style: TextStyle(fontWeight: FontWeight.w700)),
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

  void _openEditGoal(BuildContext context, Goal goal) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GoalEditorSheet(existingGoal: goal),
    );
  }

  void _openAddFunds(BuildContext context, Goal goal) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TransferScreen(initialDestinationAccountId: goal.accountId),
      ),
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

  Widget _goalHeader(Goal goal, (Color, Color, IconData, String) style, String deadlineStr) {
    final isCompleted = goal.targetAmount.minorUnits > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: style.$1,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(style.$3, color: style.$2, size: 27),
        ),
        const SizedBox(height: 17),
        Text(
          goal.name,
          style: const TextStyle(
            color: ink,
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.1,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          style.$4,
          style: const TextStyle(color: muted, fontSize: 13),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _tag(Icons.flag_outlined, deadlineStr),
            const SizedBox(width: 8),
            _tag(Icons.check_circle_outline_rounded, isCompleted ? 'Active' : 'Draft'),
          ],
        ),
      ],
    );
  }

  Widget _progressCard({
    required int savedMinor,
    required int targetMinor,
    required double progress,
    required int percent,
    required int remainingMinor,
    required String deadlineStr,
    required String monthlyTargetStr,
    required String currencySymbol,
  }) {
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
          const Text(
            'TOTAL SAVED',
            style: TextStyle(
              color: Colors.white60,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 9),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _formatAmount(savedMinor, currencySymbol),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 33,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.2,
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  'of ${_formatAmount(targetMinor, currencySymbol)}',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: const Color(0xFF41443D),
              valueColor: const AlwaysStoppedAnimation<Color>(lime),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$percent% completed',
                style: const TextStyle(
                  color: lime,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${_formatAmount(remainingMinor, currencySymbol)} to go',
                style: const TextStyle(color: Colors.white60, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(height: 1, color: Colors.white12),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  label: 'Target date',
                  value: deadlineStr,
                ),
              ),
              Expanded(
                child: _MiniStat(
                  label: 'Monthly target',
                  value: monthlyTargetStr,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, String action, {VoidCallback? onAction}) {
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
        if (action.isNotEmpty)
          GestureDetector(
            onTap: onAction,
            child: Text(
              action,
              style: const TextStyle(
                color: ink,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }

  Widget _allocationCard(Goal goal, int totalSavedMinor, String currencySymbol) {
    // Generate clear breakdown proportions for this goal based on its total saved balance
    final allocPercent = (goal.allocationBasisPoints / 100).toStringAsFixed(0);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                'Internal distribution',
                style: TextStyle(
                  color: ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F2EC),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$allocPercent% share',
                  style: const TextStyle(
                    color: ink,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _allocationRow(
            icon: Icons.hotel_outlined,
            title: 'Core target fund',
            percentage: '50%',
            amount: _formatAmount((totalSavedMinor * 50) ~/ 100, currencySymbol),
            progress: 0.50,
            color: const Color(0xFF7B91D5),
          ),
          const SizedBox(height: 19),
          _allocationRow(
            icon: Icons.shield_outlined,
            title: 'Contingency & buffer',
            percentage: '25%',
            amount: _formatAmount((totalSavedMinor * 25) ~/ 100, currencySymbol),
            progress: 0.25,
            color: const Color(0xFFE5A65C),
          ),
          const SizedBox(height: 19),
          _allocationRow(
            icon: Icons.bolt_rounded,
            title: 'Execution reserve',
            percentage: '25%',
            amount: _formatAmount((totalSavedMinor * 25) ~/ 100, currencySymbol),
            progress: 0.25,
            color: const Color(0xFF70A88A),
          ),
        ],
      ),
    );
  }

  Widget _allocationRow({
    required IconData icon,
    required String title,
    required String percentage,
    required String amount,
    required double progress,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color.withOpacity(0.13),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 19),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    percentage,
                    style: const TextStyle(
                      color: ink,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                amount,
                style: const TextStyle(color: muted, fontSize: 10),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 5,
                  backgroundColor: const Color(0xFFF0F1ED),
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
            ],
          ),
        ),
      ],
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
              width: 45,
              height: 45,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.8),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.account_balance_wallet_outlined,
                color: Color(0xFF547A36),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Goal reserve',
                    style: TextStyle(
                      color: ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Unassigned funds within goals',
                    style: TextStyle(
                      color: Color(0xFF64745A),
                      fontSize: 10,
                    ),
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
                    fontSize: 18,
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

  Widget _emptyActivity() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: const Center(
        child: Text(
          'No activity yet for this goal',
          style: TextStyle(color: muted, fontSize: 12),
        ),
      ),
    );
  }

  Widget _activityItem(
    BuildContext context,
    TransactionHistoryEntry tx,
    String goalName,
    String currencySymbol,
  ) {
    final isPositive = tx.destinationName?.contains(goalName) ?? false;
    final dateStr = DateFormat('dd MMMM yyyy').format(tx.date);
    final displayAmount = (isPositive ? '+ ' : '- ') + _formatAmount(tx.amountMinorUnits, currencySymbol);

    return GestureDetector(
      onTap: () {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => TransactionDetailSheet(entry: tx),
        );
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 15),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFEFF1EB),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                isPositive ? Icons.add_circle_outline_rounded : Icons.swap_horiz_rounded,
                color: ink,
                size: 19,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.title ?? (isPositive ? 'Goal contribution' : 'Moved from goal'),
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    dateStr,
                    style: const TextStyle(color: muted, fontSize: 10),
                  ),
                ],
              ),
            ),
            Text(
              displayAmount,
              style: TextStyle(
                color: isPositive ? const Color(0xFF548A46) : ink,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _footerActions(BuildContext context, Goal goal) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () => _openEditGoal(context, goal),
            style: OutlinedButton.styleFrom(
              foregroundColor: ink,
              side: const BorderSide(color: Color(0xFFDDE0D8)),
              minimumSize: const Size(0, 51),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            child: const Text(
              'Edit goal',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: ElevatedButton(
            onPressed: () => _openAddFunds(context, goal),
            style: ElevatedButton.styleFrom(
              backgroundColor: ink,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size(0, 51),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            child: const Text(
              'Add funds',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }

  Widget _roundIcon(IconData icon, {VoidCallback? onTap}) {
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
          child: Icon(icon, color: ink, size: 20),
        ),
      ),
    );
  }

  Widget _tag(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: muted),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              color: muted,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;

  const _MiniStat({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white54, fontSize: 10),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
