import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../components/app_balance_display.dart';
import '../../components/app_loading_state.dart';
import '../../providers/dashboard_providers.dart';
import '../../providers/transaction_providers.dart';
import '../entry/expense/expense_screen.dart';
import '../entry/income/income_screen.dart';
import '../entry/transfer/transfer_screen.dart';
import '../settings/settings_screen.dart';
import '../statistics/statistics_screen.dart';
import '../transactions/transaction_detail_sheet.dart';
import 'dashboard_redesign.dart';
import '../../../core/services/transaction_service.dart';
import '../../../core/domain/transaction.dart';

import '../transactions/transactions_screen.dart';
import '../goals/goals_screen.dart';

class DashboardScreen extends ConsumerWidget {
  final void Function(int)? onNavigateTo;
  
  const DashboardScreen({super.key, this.onNavigateTo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboardAsync = ref.watch(dashboardStateProvider);

    void handleNavigate(int index) {
      // index 0 = Home — already on this screen, intentionally do nothing.
      if (index == 0) return;

      Widget? screen;
      if (index == 1) {
        screen = const TransactionsScreen();
      } else if (index == 2) {
        screen = const GoalsScreen();
      } else if (index == 3) {
        screen = const StatisticsScreen();
      }

      if (screen != null && context.mounted) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen!));
      }
    }

    return Scaffold(
      backgroundColor: context.appColors.background,
      body: SafeArea(
        child: dashboardAsync.when(
          loading: () => const AppLoadingState(),
          error: (err, _) => Center(
            child: Text('Error: $err',
                style: AppTypography.body
                    .copyWith(color: context.appColors.textPrimary)),
          ),
          data: (state) => DashboardRedesignBody(
            state: state,
            onNavigateTo: onNavigateTo ?? handleNavigate,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Body
// ─────────────────────────────────────────────────────────────────────────────

class _DashboardBody extends ConsumerWidget {
  final DashboardState state;
  final void Function(int)? onNavigateTo;

  const _DashboardBody({required this.state, this.onNavigateTo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(transactionFilterProvider);
    final historyAsync = ref.watch(filteredTransactionHistoryProvider);

    // Show only first 5 on dashboard
    final transactions = historyAsync.asData?.value.take(5).toList() ?? [];

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        // ── Header ────────────────────────────────────────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.p24, AppSpacing.p16, AppSpacing.p24, 0),
            child: _Header(onNavigateTo: onNavigateTo),
          ),
        ),

        // ── Balance Hero ──────────────────────────────────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.p24, AppSpacing.p32, AppSpacing.p24, 0),
            child: _BalanceSection(totalBalance: state.totalBalance),
          ),
        ),

        // ── Swipe Entry Control ───────────────────────────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.p24, AppSpacing.p32, AppSpacing.p24, 0),
            child: const _SwipeEntryControl(),
          ),
        ),

        // ── Allocation Cards ──────────────────────────────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.p32),
            child: _AllocationCards(categoryBalances: state.categoryBalances),
          ),
        ),

        // ── Transaction Surface ───────────────────────────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.p24),
            child: _TransactionSurface(
              transactions: transactions,
              currentFilter: filter,
              onFilterChanged: (f) =>
                  ref.read(transactionFilterProvider.notifier).setFilter(f),
              onViewAll: () => onNavigateTo?.call(1),
            ),
          ),
        ),

        // Bottom padding for the floating nav bar
        const SliverToBoxAdapter(child: SizedBox(height: 120)),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Header
// ─────────────────────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  final void Function(int)? onNavigateTo;
  const _Header({this.onNavigateTo});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Logo + App name
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: context.appColors.textPrimary,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(
            Icons.account_balance_wallet_rounded,
            color: context.appColors.background,
            size: 18,
          ),
        ),
        const SizedBox(width: AppSpacing.p8),
        Text(
          'Alloc',
          style: AppTypography.bodyStrong.copyWith(
            color: context.appColors.textPrimary,
            letterSpacing: -0.4,
          ),
        ),
        const Spacer(),
        // Analytics button
        _HeaderAction(
          icon: Icons.bar_chart_rounded,
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const StatisticsScreen())),
        ),
        const SizedBox(width: AppSpacing.p8),
        // Settings button
        _HeaderAction(
          icon: Icons.settings_outlined,
          onTap: () =>
              Navigator.of(context).push(SettingsScreen.route()),
        ),
      ],
    );
  }
}

class _HeaderAction extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _HeaderAction({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: context.appColors.surfaceElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: context.appColors.border.withValues(alpha: 0.5),
              width: 0.5),
        ),
        child: Icon(icon,
            size: 18, color: context.appColors.textSecondary),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Balance Hero
// ─────────────────────────────────────────────────────────────────────────────

class _BalanceSection extends StatelessWidget {
  final int totalBalance;
  const _BalanceSection({required this.totalBalance});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Total Balance',
              style: AppTypography.label.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.p16),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: AppBalanceDisplay(
            minorUnits: totalBalance,
            valueStyle: const TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w600,
              letterSpacing: -2,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Allocation Cards
// ─────────────────────────────────────────────────────────────────────────────

final _cardIcons = <String, IconData>{
  'necessities': Icons.home_outlined,
  'savings': Icons.savings_outlined,
  'investment': Icons.trending_up_rounded,
  'personal': Icons.person_outline_rounded,
  'goals': Icons.flag_outlined,
  'entertainment': Icons.movie_outlined,
  'food': Icons.restaurant_outlined,
  'transport': Icons.directions_car_outlined,
  'health': Icons.favorite_border_rounded,
};

IconData _iconForCategory(String name) {
  final lower = name.toLowerCase();
  for (final entry in _cardIcons.entries) {
    if (lower.contains(entry.key)) return entry.value;
  }
  return Icons.category_outlined;
}

class _AllocationCards extends StatelessWidget {
  final List<CategoryBalance> categoryBalances;
  const _AllocationCards({required this.categoryBalances});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 148,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.p24),
        itemCount: categoryBalances.length + 1, // +1 for the "more" card
        itemBuilder: (context, index) {
          if (index == categoryBalances.length) {
            return _MoreCard();
          }
          final cat = categoryBalances[index];
          return _AllocationCard(category: cat);
        },
      ),
    );
  }
}

class _AllocationCard extends StatelessWidget {
  final CategoryBalance category;
  const _AllocationCard({required this.category});

  @override
  Widget build(BuildContext context) {
    final icon = _iconForCategory(category.categoryName);

    return Container(
      width: 148,
      margin: const EdgeInsets.only(right: AppSpacing.p12),
      padding: const EdgeInsets.all(AppSpacing.p16),
      decoration: BoxDecoration(
        color: context.appColors.surfaceElevated,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMedium),
        border: Border.all(
          color: context.appColors.border.withValues(alpha: 0.5),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: context.appColors.background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: context.appColors.border.withValues(alpha: 0.5),
                width: 0.5,
              ),
            ),
            child: Icon(icon,
                size: 16, color: context.appColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.p8),
          Text(
            category.categoryName,
            style: AppTypography.caption.copyWith(
              color: context.appColors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: AppBalanceDisplay(
              minorUnits: category.balance,
              valueStyle: AppTypography.label.copyWith(
                color: context.appColors.textPrimary,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MoreCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 100,
      margin: const EdgeInsets.only(right: AppSpacing.p24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMedium),
        border: Border.all(
          color: context.appColors.border.withValues(alpha: 0.6),
          width: 0.5,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.arrow_forward_rounded,
              size: 20, color: context.appColors.textSecondary),
          const SizedBox(height: AppSpacing.p8),
          Text(
            'More',
            style: AppTypography.caption.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Swipe Entry Control
// ─────────────────────────────────────────────────────────────────────────────

class _SwipeEntryControl extends StatefulWidget {
  const _SwipeEntryControl();

  @override
  State<_SwipeEntryControl> createState() => _SwipeEntryControlState();
}

class _SwipeEntryControlState extends State<_SwipeEntryControl>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _animation;

  double _dragOffset = 0.0;
  final double _maxDrag = 100.0; // max logical pixels the knob can move

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _animation = Tween<double>(begin: 0.0, end: 0.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );

    _controller.addListener(() {
      setState(() {
        _dragOffset = _animation.value;
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    setState(() {
      _dragOffset += details.primaryDelta!;
      if (_dragOffset > _maxDrag) _dragOffset = _maxDrag;
      if (_dragOffset < -_maxDrag) _dragOffset = -_maxDrag;
    });
  }

  void _onDragEnd(DragEndDetails details) {
    if (_dragOffset > _maxDrag * 0.6) {
      // Swipe Right -> Income
      _navigateTo(const IncomeScreen());
      _animateTo(0.0);
    } else if (_dragOffset < -_maxDrag * 0.6) {
      // Swipe Left -> Expense
      _navigateTo(const ExpenseScreen());
      _animateTo(0.0);
    } else {
      // Snap back to center
      _animateTo(0.0);
    }
  }

  void _onTap() {
    _navigateTo(const TransferScreen());
  }

  Future<void> _animateTo(double target) {
    _animation.removeListener(_updateState); // Prevent double firing if reusing
    final tween = Tween<double>(begin: _dragOffset, end: target);
    _animation = tween.animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _controller.forward(from: 0.0);
    return Future.delayed(const Duration(milliseconds: 300));
  }

  void _updateState() {
    setState(() {
      _dragOffset = _animation.value;
    });
  }

  void _resetPosition() {
    setState(() {
      _dragOffset = 0.0;
    });
  }

  void _navigateTo(Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Determine Knob Color and Icon based on drag
    Color? knobColor = context.appColors.primaryAction;
    IconData knobIcon = Icons.swap_horiz_rounded;
    
    if (_dragOffset > 0) {
      final double progress = (_dragOffset / _maxDrag).clamp(0.0, 1.0);
      knobColor = Color.lerp(context.appColors.primaryAction, context.appColors.income, progress);
      if (_dragOffset > 20) knobIcon = Icons.arrow_downward_rounded;
    } else if (_dragOffset < 0) {
      final double progress = (_dragOffset.abs() / _maxDrag).clamp(0.0, 1.0);
      knobColor = Color.lerp(context.appColors.primaryAction, context.appColors.expense, progress);
      if (_dragOffset < -20) knobIcon = Icons.arrow_upward_rounded;
    }

    return Container(
      height: 64,
      decoration: BoxDecoration(
        color: context.appColors.surfaceElevated,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: context.appColors.border.withValues(alpha: 0.5),
          width: 0.5,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Labels
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 24.0),
                child: Text(
                  'Expense',
                  style: AppTypography.label.copyWith(
                    color: context.appColors.textSecondary.withValues(alpha: 0.6),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 24.0),
                child: Text(
                  'Income',
                  style: AppTypography.label.copyWith(
                    color: context.appColors.textSecondary.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ],
          ),
          
          // Center Text
          AnimatedOpacity(
            opacity: _dragOffset.abs() > 20 ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 150),
            child: Text(
              'Transfer',
              style: AppTypography.label.copyWith(
                color: context.appColors.textSecondary.withValues(alpha: 0.6),
              ),
            ),
          ),

          // Knob
          Transform.translate(
            offset: Offset(_dragOffset, 0),
            child: GestureDetector(
              onHorizontalDragUpdate: _onDragUpdate,
              onHorizontalDragEnd: _onDragEnd,
              onTap: _onTap,
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: knobColor,
                  shape: BoxShape.circle,
                  boxShadow: [
                    if (knobColor != null)
                      BoxShadow(
                        color: knobColor.withValues(alpha: 0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                  ],
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  child: Icon(
                    knobIcon,
                    key: ValueKey(knobIcon),
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


// ─────────────────────────────────────────────────────────────────────────────
// Transaction Surface
// ─────────────────────────────────────────────────────────────────────────────

class _TransactionSurface extends StatelessWidget {
  final List<TransactionHistoryEntry> transactions;
  final TransactionFilter currentFilter;
  final void Function(TransactionFilter) onFilterChanged;
  final VoidCallback? onViewAll;

  const _TransactionSurface({
    required this.transactions,
    required this.currentFilter,
    required this.onFilterChanged,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.appColors.surfaceElevated,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLarge),
        ),
        border: Border.all(
          color: context.appColors.border.withValues(alpha: 0.4),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.p24, AppSpacing.p24, AppSpacing.p24, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Transactions', style: AppTypography.title),
                if (transactions.isNotEmpty)
                  GestureDetector(
                    onTap: onViewAll,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'View all',
                          style: AppTypography.caption.copyWith(
                            color: context.appColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(Icons.chevron_right_rounded,
                            size: 16,
                            color: context.appColors.textSecondary),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // Filter chips
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.p24, AppSpacing.p16, AppSpacing.p24, 0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _FilterChip(
                    label: 'All',
                    selected: currentFilter == TransactionFilter.all,
                    onTap: () => onFilterChanged(TransactionFilter.all),
                  ),
                  const SizedBox(width: AppSpacing.p8),
                  _FilterChip(
                    label: 'Income',
                    selected: currentFilter == TransactionFilter.income,
                    onTap: () => onFilterChanged(TransactionFilter.income),
                  ),
                  const SizedBox(width: AppSpacing.p8),
                  _FilterChip(
                    label: 'Expenses',
                    selected: currentFilter == TransactionFilter.expense,
                    onTap: () => onFilterChanged(TransactionFilter.expense),
                  ),
                  const SizedBox(width: AppSpacing.p8),
                  _FilterChip(
                    label: 'Transfers',
                    selected: currentFilter == TransactionFilter.transfer,
                    onTap: () => onFilterChanged(TransactionFilter.transfer),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.p8),

          // Transaction list
          if (transactions.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.p24, AppSpacing.p24, AppSpacing.p24, AppSpacing.p32),
              child: Text(
                'No transactions yet.',
                style: AppTypography.body
                    .copyWith(color: context.appColors.textSecondary),
              ),
            )
          else
            ...transactions.map((entry) => _DashboardTransactionTile(
                  entry: entry,
                  onTap: () {},
                )),

          const SizedBox(height: AppSpacing.p8),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.p16, vertical: AppSpacing.p8),
        decoration: BoxDecoration(
          color: selected
              ? context.appColors.textPrimary
              : context.appColors.background,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? context.appColors.textPrimary
                : context.appColors.border,
            width: 0.5,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.caption.copyWith(
            color: selected
                ? context.appColors.background
                : context.appColors.textSecondary,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Dashboard Transaction Tile
// ─────────────────────────────────────────────────────────────────────────────

class _DashboardTransactionTile extends StatelessWidget {
  final TransactionHistoryEntry entry;
  final VoidCallback onTap;

  const _DashboardTransactionTile({
    required this.entry,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM d');

    String title;
    IconData icon;
    Color iconBg;

    switch (entry.type) {
      case TransactionType.income:
        title = entry.title ?? entry.sourceName ?? 'Income';
        icon = Icons.arrow_downward_rounded;
        iconBg = context.appColors.income.withValues(alpha: 0.12);
        break;
      case TransactionType.expense:
        title = entry.title ?? entry.destinationName ?? 'Expense';
        icon = Icons.arrow_upward_rounded;
        iconBg = context.appColors.surfaceElevated;
        break;
      case TransactionType.transfer:
        title = entry.title ??
            '${entry.sourceName ?? 'From'} → ${entry.destinationName ?? 'To'}';
        icon = Icons.swap_horiz_rounded;
        iconBg = context.appColors.surfaceElevated;
        break;
    }

    final isIncome = entry.type == TransactionType.income;
    final prefix = isIncome ? '+' : (entry.type == TransactionType.expense ? '-' : '');

    // Secondary label: category info
    String secondary = dateFormat.format(entry.date);
    if (entry.destinationName != null &&
        entry.type == TransactionType.expense) {
      secondary = '${entry.destinationName} · $secondary';
    } else if (entry.sourceName != null &&
        entry.type == TransactionType.income) {
      secondary = '${entry.sourceName} · $secondary';
    }

    return InkWell(
      onTap: () => TransactionDetailSheet.show(context, entry),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.p24, AppSpacing.p12, AppSpacing.p24, AppSpacing.p12),
        child: Row(
          children: [
            // Icon avatar
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                size: 20,
                color: isIncome
                    ? context.appColors.income
                    : context.appColors.textSecondary,
              ),
            ),
            const SizedBox(width: AppSpacing.p12),
            // Title + secondary
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.bodyStrong.copyWith(
                        color: context.appColors.textPrimary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    secondary,
                    style: AppTypography.caption.copyWith(
                        color: context.appColors.textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.p12),
            // Amount
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    if (prefix.isNotEmpty)
                      Text(
                        prefix,
                        style: AppTypography.bodyStrong.copyWith(
                          color: isIncome
                              ? context.appColors.income
                              : context.appColors.textPrimary,
                        ),
                      ),
                    AppBalanceDisplay(
                      minorUnits: entry.amountMinorUnits,
                      valueStyle: AppTypography.bodyStrong.copyWith(
                        color: isIncome
                            ? context.appColors.income
                            : context.appColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
