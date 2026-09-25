import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../components/app_balance_display.dart';
import '../../providers/dashboard_providers.dart';
import '../../providers/transaction_providers.dart';
import '../../providers/settings_providers.dart';
import '../../../core/domain/transaction.dart';
import '../../../core/services/transaction_service.dart';
import '../entry/expense/expense_screen.dart';
import '../entry/income/income_screen.dart';
import '../entry/transfer/transfer_screen.dart';
import '../settings/settings_screen.dart';
import '../transactions/transaction_detail_sheet.dart';
import '../../components/app_transaction_tile.dart';
import 'portfolio_pie_chart.dart';
import 'swipe_action_widget.dart';

// ──────────────────────────────────────�// ─────────────────────────────────────────────
//  Dashboard Body
// ─────────────────────────────────────────────
//
//  Rebuild scope:
//  • DashboardRedesignBody rebuilds only when dashboardState changes (balance,
//    categories) — driven by dashboardStateProvider in DashboardScreen.
//  • _BankCardHeroData (ConsumerWidget) watches filteredTransactionHistoryProvider
//    and primaryCurrencyProvider independently. Only it rebuilds on transaction
//    stream updates, not the whole body.
//  • The recent-transactions list section is isolated in _RecentTransactionsList,
//    which also self-watches filteredTransactionHistoryProvider.

class DashboardRedesignBody extends StatelessWidget {
  final DashboardState state;
  final void Function(int)? onNavigateTo;

  const DashboardRedesignBody({super.key, required this.state, this.onNavigateTo});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(-0.2, -0.6),
          radius: 1.3,
          colors: isDark
              ? const [Color(0xFF1E40AF), Color(0xFF0F172A)]
              : [context.appColors.primaryAction.withValues(alpha: 0.1), context.appColors.background],
        ),
      ),
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── Bank Card Hero ──
          // RepaintBoundary isolates this card's raster layer from the rest of
          // the scroll view. Scrolling composites the cached texture without
          // re-painting. The boundary does NOT prevent widget rebuilds — that is
          // handled by _BankCardHeroData watching its own providers below.
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: RepaintBoundary(
                child: _BankCardHeroData(
                  totalBalance: state.totalBalance,
                  isDark: isDark,
                  onNavigateTo: onNavigateTo,
                ),
              ),
            ),
          ),

          // ── Portfolio Breakdown ──
          SliverToBoxAdapter(
            child: PortfolioBreakdownSection(
              categories: state.categoryBalances,
              totalBalance: state.totalBalance,
            ),
          ),

          // ── Recent Transactions ──
          // Self-contained: watches filteredTransactionHistoryProvider here,
          // so only this sliver rebuilds when the transaction stream emits.
          _RecentTransactionsList(
            isDark: isDark,
            onNavigateTo: onNavigateTo,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Bank Card Hero — data wrapper
//
//  Watches the transaction stream and currency provider independently so that
//  only this widget rebuilds when those values change, not DashboardRedesignBody.
// ─────────────────────────────────────────────

class _BankCardHeroData extends ConsumerWidget {
  final int totalBalance;
  final bool isDark;
  final void Function(int)? onNavigateTo;

  const _BankCardHeroData({
    required this.totalBalance,
    required this.isDark,
    this.onNavigateTo,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(filteredTransactionHistoryProvider);
    final lastTx = historyAsync.asData?.value.firstOrNull;
    final currencyCode = ref.watch(primaryCurrencyProvider).asData?.value ?? 'AED';

    return _BankCardHero(
      totalBalance: totalBalance,
      currencyCode: currencyCode,
      isDark: isDark,
      lastTx: lastTx,
      onNavigateTo: onNavigateTo,
    );
  }
}

// ─────────────────────────────────────────────
//  Recent Transactions List — isolated sliver
//
//  Self-watches filteredTransactionHistoryProvider so only this section
//  rebuilds when transactions change.
// ─────────────────────────────────────────────

class _RecentTransactionsList extends ConsumerWidget {
  final bool isDark;
  final void Function(int)? onNavigateTo;

  const _RecentTransactionsList({required this.isDark, this.onNavigateTo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(filteredTransactionHistoryProvider);
    final transactions = historyAsync.asData?.value.take(15).toList() ?? [];

    if (transactions.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox(height: 120));
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent transactions',
                  style: TextStyle(
                    color: isDark ? Colors.white.withValues(alpha: 0.5) : context.appColors.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                GestureDetector(
                  onTap: () => onNavigateTo?.call(1),
                  child: Text(
                    'View all',
                    style: TextStyle(
                      color: isDark ? Colors.white.withValues(alpha: 0.8) : context.appColors.primaryAction,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                      decorationColor: isDark
                          ? Colors.white.withValues(alpha: 0.3)
                          : context.appColors.primaryAction.withValues(alpha: 0.3),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final tx = transactions[index];
                return AppTransactionTile(
                  entry: tx,
                  onTap: () => TransactionDetailSheet.show(context, tx),
                );
              },
              childCount: transactions.length,
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  Bank Card Hero  (fixed-height Dribbble style)
// ─────────────────────────────────────────────

class _BankCardHero extends StatelessWidget {
  final int totalBalance;
  final String currencyCode;
  final bool isDark;
  final TransactionHistoryEntry? lastTx;
  final void Function(int)? onNavigateTo;

  const _BankCardHero({
    required this.totalBalance,
    required this.currencyCode,
    required this.isDark,
    required this.lastTx,
    this.onNavigateTo,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0B1221) : context.appColors.surface,
        borderRadius: BorderRadius.circular(40),
        boxShadow: [
          if (isDark) ...[
            BoxShadow(color: const Color(0xFF1E3A8A).withValues(alpha: 0.35), blurRadius: 60, offset: const Offset(0, 30), spreadRadius: -10),
            BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 30, offset: const Offset(0, 15)),
          ] else ...[
            BoxShadow(color: context.appColors.primaryAction.withValues(alpha: 0.15), blurRadius: 40, offset: const Offset(0, 20)),
          ]
        ],
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.06) : context.appColors.border,
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(40),
        child: Column(
          mainAxisSize: MainAxisSize.min, // Auto-adjusts height to its contents!
          children: [
            // ── Header Stack (gradient + nav icons) ──
            Stack(
              clipBehavior: Clip.none,
              children: [
                // Blue gradient header
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? const [Color(0xFF3B82F6), Color(0xFF2563EB), Color(0xFF1D4ED8)]
                          : [
                              context.appColors.primaryAction.withValues(alpha: 0.8),
                              context.appColors.primaryAction,
                            ],
                    ),
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(44)),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      children: [
                        // Top row: avatar + settings
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 34, height: 34,
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFFFDBA74) : context.appColors.surfaceElevated,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1.5),
                                  ),
                                  child: Icon(Icons.person, size: 20, color: isDark ? Colors.brown.shade700 : context.appColors.primaryAction),
                                ),
                                const SizedBox(width: 10),
                                const Text('Alloc', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.2)),
                              ],
                            ),
                            GestureDetector(
                              onTap: () => Navigator.of(context).push(SettingsScreen.route()),
                              child: Container(
                                width: 32, height: 32,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 1),
                                ),
                                child: const Icon(Icons.settings_outlined, color: Colors.white, size: 16),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        // Balance label chip
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.18), width: 1),
                          ),
                          child: const Text('TOTAL BALANCE', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
                        ),
                        const SizedBox(height: 14),
                        // Balance amount (AppBalanceDisplay already includes currency code)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: AppBalanceDisplay(
                            minorUnits: totalBalance,
                            valueStyle: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w800, height: 1.0, letterSpacing: -1.2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Nav icons row (overlapping header bottom)
                Positioned(
                  bottom: -36, // Increased offset so the *circle* straddles the edge, not the whole column
                  left: 16,
                  right: 16,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Padding(padding: const EdgeInsets.only(right: 24), child: _GlassyNavButton(icon: Icons.home_rounded, label: 'Home', onTap: () => onNavigateTo?.call(0))),
                        Padding(padding: const EdgeInsets.only(right: 24), child: _GlassyNavButton(icon: Icons.receipt_long_rounded, label: 'Transactions', onTap: () => onNavigateTo?.call(1))),
                        Padding(padding: const EdgeInsets.only(right: 24), child: _GlassyNavButton(icon: Icons.flag_rounded, label: 'Goals', onTap: () => onNavigateTo?.call(2))),
                        _GlassyNavButton(icon: Icons.insights_rounded, label: 'Stats', onTap: () => onNavigateTo?.call(3)),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 52), // Increased space for the overlapping nav icons (since we pushed them down further)

            // ── Bottom section ──
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch, // Forces card to take full width regardless of text length
                children: [
                  // "Last transaction" + "View all"
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Last transaction',
                        style: TextStyle(
                          color: isDark ? Colors.white.withValues(alpha: 0.45) : context.appColors.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => onNavigateTo?.call(1),
                        child: Text(
                          'View all',
                          style: TextStyle(
                            color: isDark ? Colors.white.withValues(alpha: 0.7) : context.appColors.primaryAction,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            decoration: TextDecoration.underline,
                            decorationColor: isDark ? Colors.white.withValues(alpha: 0.3) : context.appColors.primaryAction.withValues(alpha: 0.3),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Transaction card
                  _buildLastTransactionCard(context, isDark),

                  const SizedBox(height: 20), // Natural spacing instead of a Spacer

                  // Action buttons row (SwipeActionWidget)
                  SwipeActionWidget(
                    onIncome: () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: context.appColors.surface,
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                      builder: (_) => const IncomeScreen(),
                    ),
                    onExpense: () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: context.appColors.surface,
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                      builder: (_) => const ExpenseScreen(),
                    ),
                    onTransfer: () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: context.appColors.surface,
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                      builder: (_) => const TransferScreen(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLastTransactionCard(BuildContext context, bool isDark) {
    // Real data if available, otherwise show a placeholder
    final isIncome = lastTx?.type == TransactionType.income;
    final dateFormat = DateFormat('MMM d  \u2022  HH:mm');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF151E2E) : context.appColors.surfaceElevated,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.06) : context.appColors.border,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 46, height: 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: lastTx == null
                    ? [const Color(0xFF94A3B8), const Color(0xFF64748B)]
                    : isIncome
                        ? [const Color(0xFF86EFAC), const Color(0xFF4ADE80)]
                        : [const Color(0xFFF9A8D4), const Color(0xFFF472B6)],
              ),
              shape: BoxShape.circle,
            ),
            child: lastTx == null
                ? null
                : Icon(
                    isIncome ? Icons.arrow_downward_rounded : Icons.shopping_bag_outlined,
                    color: Colors.white,
                    size: 22,
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lastTx?.title ?? 'No transactions yet',
                  style: TextStyle(
                    color: isDark ? Colors.white : context.appColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  lastTx != null ? dateFormat.format(lastTx!.date) : 'Add your first transaction',
                  style: TextStyle(
                    color: isDark ? Colors.white.withValues(alpha: 0.35) : context.appColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (lastTx != null)
            AppBalanceDisplay(
              minorUnits: lastTx!.amountMinorUnits,
              valueStyle: TextStyle(
                color: isDark ? Colors.white : context.appColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
        ],
      ),
    );
  }

  // _navAvatar is removed — replaced by _NavAvatarButton widget below.


}

// ─────────────────────────────────────────────
//  Recent Transaction Row
// ─────────────────────────────────────────────



// ─────────────────────────────────────────────
//  Glassy Nav Button — matches Settings button style exactly
// ─────────────────────────────────────────────

class _GlassyNavButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _GlassyNavButton({
    required this.icon,
    required this.label,
    this.onTap,
  });

  @override
  State<_GlassyNavButton> createState() => _GlassyNavButtonState();
}

class _GlassyNavButtonState extends State<_GlassyNavButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.82).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut, reverseCurve: Curves.easeOutBack),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails _) => _ctrl.forward();
  void _onTapUp(TapUpDetails _)   => _ctrl.reverse();
  void _onTapCancel()              => _ctrl.reverse();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _onTapDown,
      onTap: widget.onTap,   // confirmed tap → navigation
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      child: ScaleTransition(
        scale: _scale,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Glassy circle — same style as the Settings button
            ClipOval(
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(widget.icon, size: 20, color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              widget.label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.75),
                fontSize: 10,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Pressable Button — scale squeeze wrapper
// ─────────────────────────────────────────────

class _PressableButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;

  const _PressableButton({required this.child, required this.onTap});

  @override
  State<_PressableButton> createState() => _PressableButtonState();
}

class _PressableButtonState extends State<_PressableButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.88).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut, reverseCurve: Curves.easeOutBack),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _ctrl.forward(),
      onTap: widget.onTap,
      onTapUp: (_) => _ctrl.reverse(),
      onTapCancel: () => _ctrl.reverse(),
      child: ScaleTransition(scale: _scale, child: widget.child),
    );
  }
}

