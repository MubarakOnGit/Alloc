import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/transaction.dart';
import '../../components/app_loading_state.dart';
import '../../components/category_icon_picker.dart';
import '../../providers/auth_provider.dart';
import '../../providers/balance_providers.dart';
import '../../providers/category_providers.dart';
import '../../providers/dashboard_providers.dart';
import '../../providers/settings_providers.dart';
import '../../providers/transaction_providers.dart';
import '../categories/bucket_detail_screen.dart';
import '../categories/categories_detailed_screen.dart';
import '../entry/expense/expense_screen.dart';
import '../entry/income/income_screen.dart';
import '../entry/transfer/transfer_screen.dart';
import '../goals/goals_screen.dart';
import '../main_shell.dart';
import '../settings/settings_screen.dart';
import '../transactions/transaction_detail_sheet.dart';
import '../transactions/transactions_screen.dart';

class DashboardScreen extends ConsumerWidget {
  final void Function(int)? onNavigateTo;
  final bool isEmbeddedInShell;

  const DashboardScreen({
    super.key,
    this.onNavigateTo,
    this.isEmbeddedInShell = false,
  });

  static const Color ink = Color(0xFF101110);
  static const Color lime = Color(0xFFB9F36B);
  static const Color bg = Color(0xFFF6F7F4);
  static const Color grey = Color(0xFF92958F);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboardAsync = ref.watch(dashboardStateProvider);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        bottom: false,
        child: dashboardAsync.when(
          loading: () => const AppLoadingState(),
          error: (err, _) => Center(
            child: Text(
              'Error loading dashboard: $err',
              style: const TextStyle(color: ink, fontSize: 14),
            ),
          ),
          data: (state) => _AllocHomeContent(
            state: state,
            onNavigateTo: onNavigateTo,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddTransactionModal(context),
        backgroundColor: ink,
        foregroundColor: Colors.white,
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        icon: const Icon(Icons.add, color: lime, size: 22),
        label: const Text(
          'Add transaction',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            letterSpacing: 0.1,
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      bottomNavigationBar: (isEmbeddedInShell || onNavigateTo != null)
          ? null
          : _buildBottomBar(context),
    );
  }

  void _showAddTransactionModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => const _AddTransactionActionSheet(),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Color(0xFFECEDE9), width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(Icons.home_rounded, 'Home', true, () {}),
              _buildNavItem(Icons.receipt_long_outlined, 'Activity', false, () {
                MainShell.switchToTab(context, 1, onNavigateTo: onNavigateTo);
              }),
              _buildNavItem(Icons.pie_chart_outline_rounded, 'Buckets', false, () {
                MainShell.switchToTab(context, 2, onNavigateTo: onNavigateTo);
              }),
              _buildNavItem(Icons.flag_outlined, 'Goals', false, () {
                MainShell.switchToTab(context, 3, onNavigateTo: onNavigateTo);
              }),
              _buildNavItem(Icons.person_outline_rounded, 'Profile', false, () {
                MainShell.switchToTab(context, 4, onNavigateTo: onNavigateTo);
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, bool active, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: active ? ink : grey,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                color: active ? ink : grey,
                fontWeight: active ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Home Content Widget
// ─────────────────────────────────────────────────────────────────────────────

class _AllocHomeContent extends ConsumerStatefulWidget {
  final DashboardState state;
  final void Function(int)? onNavigateTo;

  const _AllocHomeContent({
    required this.state,
    this.onNavigateTo,
  });

  @override
  ConsumerState<_AllocHomeContent> createState() => _AllocHomeContentState();
}

class _AllocHomeContentState extends ConsumerState<_AllocHomeContent> {
  static const Color ink = DashboardScreen.ink;
  static const Color lime = DashboardScreen.lime;
  static const Color grey = DashboardScreen.grey;

  final Set<String> _expandedCategoryIds = {};

  @override
  Widget build(BuildContext context) {
    final currencyAsync = ref.watch(primaryCurrencyProvider);
    final currency = currencyAsync.value ?? 'INR';

    final totalIncomeAsync = ref.watch(totalIncomeProvider);
    final totalExpensesAsync = ref.watch(totalExpensesProvider);
    final totalIncome = totalIncomeAsync.value ?? 0;
    final totalExpenses = totalExpensesAsync.value ?? 0;
    final totalBase = totalIncome > 0 ? totalIncome : widget.state.totalBalance;

    final breakdownAsync = ref.watch(allocationBreakdownProvider);
    final slices = breakdownAsync.value ?? [];

    final spendingMapAsync = ref.watch(categorySpendingMapProvider);
    final spendingMap = spendingMapAsync.value ?? {};

    final categoryTreeAsync = ref.watch(categoryTreeProvider);
    final categoryTree = categoryTreeAsync.value ?? [];

    final user = ref.watch(currentUserProvider);
    final userName = user?.email?.split('@').first ?? 'Mubarak';

    return RefreshIndicator(
      color: ink,
      backgroundColor: Colors.white,
      onRefresh: () async {
        ref.invalidate(dashboardStateProvider);
        ref.invalidate(allocationBreakdownProvider);
        ref.invalidate(categorySpendingMapProvider);
        ref.invalidate(categoryAllocationsProvider(null));
        ref.invalidate(totalIncomeProvider);
        ref.invalidate(totalExpensesProvider);
        ref.invalidate(categoryTreeProvider);
        ref.invalidate(spendableCategoriesProvider);
        ref.invalidate(transactionHistoryProvider);
        await ref.read(dashboardStateProvider.future);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 15, 22, 110),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildHeader(context, ref, user),
                const SizedBox(height: 30),
                _buildGreeting(userName),
                const SizedBox(height: 21),
                _buildBalanceCard(currency, totalIncome, totalExpenses),
                const SizedBox(height: 29),
                _buildSectionHeader(
                  'Your money flow',
                  'THIS MONTH',
                  () {
                    ref.read(activitySubTabProvider.notifier).setSubTab(1);
                    MainShell.switchToTab(context, 1, onNavigateTo: widget.onNavigateTo);
                  },
                ),
                const SizedBox(height: 15),
                _buildDistributionCard(slices),
                const SizedBox(height: 29),
                _buildSectionHeader(
                  'Your allocations',
                  'VIEW ALL',
                  () => MainShell.switchToTab(context, 2, onNavigateTo: widget.onNavigateTo),
                ),
                const SizedBox(height: 14),
                ..._buildBucketCards(slices, spendingMap, currency, categoryTree, totalBase),
                const SizedBox(height: 24),
                _buildActivitySection(context, ref, currency),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader(BuildContext context, WidgetRef ref, dynamic user) {
    final initial = user?.email?.isNotEmpty == true
        ? user!.email![0].toUpperCase()
        : 'M';

    return Row(
      children: [
        const Text(
          'alloc',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            letterSpacing: -1.8,
            color: ink,
          ),
        ),
        const Text(
          '.',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: Color(0xFF79B93B),
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: () => MainShell.switchToTab(context, 4, onNavigateTo: widget.onNavigateTo),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              size: 22,
              color: ink,
            ),
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: () => MainShell.switchToTab(context, 4, onNavigateTo: widget.onNavigateTo),
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: CircleAvatar(
              radius: 19,
              backgroundColor: ink,
              child: Text(
                initial,
                style: const TextStyle(
                  color: lime,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─── Greeting ──────────────────────────────────────────────────────────────

  Widget _buildGreeting(String userName) {
    final hour = DateTime.now().hour;
    String period;
    if (hour < 12) {
      period = 'MORNING';
    } else if (hour < 17) {
      period = 'AFTERNOON';
    } else {
      period = 'EVENING';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'GOOD $period, ${userName.toUpperCase()}',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
            color: grey,
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'Your money,',
          style: TextStyle(
            fontSize: 29,
            height: 1.1,
            letterSpacing: -1.2,
            fontWeight: FontWeight.w800,
            color: ink,
          ),
        ),
        const Text(
          'under your control.',
          style: TextStyle(
            fontSize: 29,
            height: 1.1,
            letterSpacing: -1.2,
            fontWeight: FontWeight.w800,
            color: ink,
          ),
        ),
      ],
    );
  }

  // ─── Balance Card ──────────────────────────────────────────────────────────

  Widget _buildBalanceCard(String currency, int totalIncome, int totalExpenses) {
    final totalAvailableStr = _formatAmount(widget.state.totalBalance, currency);
    final totalIncomeStr = _formatAmount(totalIncome, currency);
    final totalSpentStr = _formatAmount(totalExpenses, currency);

    final totalTurnover = totalIncome > 0 ? totalIncome : (widget.state.totalBalance + totalExpenses);
    final spentRatio = totalTurnover > 0 ? (totalExpenses / totalTurnover).clamp(0.0, 1.0) : 0.0;
    final int spentFlex = (spentRatio * 100).round().clamp(1, 100);
    final int unspentFlex = 100 - spentFlex;

    return Container(
      padding: const EdgeInsets.all(23),
      decoration: BoxDecoration(
        color: ink,
        borderRadius: BorderRadius.circular(27),
        boxShadow: [
          BoxShadow(
            color: ink.withValues(alpha: 0.16),
            blurRadius: 25,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_outlined,
                  color: lime,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'TOTAL AVAILABLE',
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: 10,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.more_horiz,
                color: Colors.white54,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            totalAvailableStr,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 38,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.8,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Your total unspent money',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 23),
          Container(
            height: 7,
            decoration: BoxDecoration(
              color: Colors.white12,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: spentFlex,
                  child: Container(
                    decoration: BoxDecoration(
                      color: lime,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                if (unspentFlex > 0)
                  Expanded(
                    flex: unspentFlex,
                    child: const SizedBox(),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 19),
          Row(
            children: [
              _buildBalanceMetric('TOTAL INCOME', totalIncomeStr),
              const Spacer(),
              _buildBalanceMetric('TOTAL SPENT', totalSpentStr),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceMetric(String label, String amount) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 9,
            letterSpacing: 1,
            color: Colors.white54,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          amount,
          style: const TextStyle(
            fontSize: 17,
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, String action, VoidCallback onTap) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: ink,
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Row(
            children: [
              Text(
                action,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: grey,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.arrow_forward_ios, size: 10, color: grey),
            ],
          ),
        ),
      ],
    );
  }

  // ─── Distribution Card ─────────────────────────────────────────────────────

  Widget _buildDistributionCard(List<AllocationSlice> slices) {
    final sortedSlices = List<AllocationSlice>.from(slices)
      ..sort((a, b) => b.basisPoints.compareTo(a.basisPoints));

    final totalBasisPoints = sortedSlices.fold(0, (sum, s) => sum + s.basisPoints);
    final totalPercent = (totalBasisPoints / 100).round();

    final items = <_DistributionItem>[];
    for (var i = 0; i < sortedSlices.length; i++) {
      final s = sortedSlices[i];
      final color = _getCategoryColor(s.categoryName, i);
      final percent = s.basisPoints / 100.0;
      items.add(_DistributionItem(
        name: s.categoryName,
        percent: percent,
        color: color,
      ));
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(23),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 112,
            height: 112,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(112, 112),
                  painter: _DistributionChartPainter(items),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$totalPercent%',
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                        color: ink,
                      ),
                    ),
                    const Text(
                      'ALLOCATED',
                      style: TextStyle(
                        fontSize: 8,
                        color: grey,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: items.isEmpty
                  ? [
                      const Text(
                        'No allocation rules configured yet.',
                        style: TextStyle(color: grey, fontSize: 12),
                      ),
                    ]
                  : items.map((item) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: item.color,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                item.name,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: ink,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${item.percent.toStringAsFixed(0)}%',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: ink,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Bucket Cards ──────────────────────────────────────────────────────────

  List<Widget> _buildBucketCards(
    List<AllocationSlice> slices,
    Map<String, int> spendingMap,
    String currency,
    List<CategoryTreeNode> categoryTree,
    int totalBase,
  ) {
    final sliceMap = {for (final s in slices) s.categoryId: s};
    final treeMap = {for (final node in categoryTree) node.entity.category.id: node};
    final customIcons = ref.watch(categoryIconsMapProvider).value ?? {};

    final sortedBalances = List<CategoryBalance>.from(widget.state.categoryBalances)
      ..sort((a, b) => b.balance.compareTo(a.balance));

    final cards = <Widget>[];
    for (var i = 0; i < sortedBalances.length; i++) {
      final cb = sortedBalances[i];
      final slice = sliceMap[cb.categoryId];
      final percent = slice != null ? (slice.basisPoints / 100).round() : 0;
      final parentAllocatedMinor = (totalBase * (slice?.basisPoints ?? 0)) ~/ 10000;
      final spentAmount = spendingMap[cb.categoryId] ?? 0;
      final color = _getCategoryColor(cb.categoryName, i);
      final icon = _getCategoryIcon(cb.categoryName);

      final total = cb.balance + spentAmount;
      final progress = total > 0 ? (spentAmount / total).clamp(0.0, 1.0) : 0.0;

      final node = treeMap[cb.categoryId];
      final children = node?.children ?? [];
      final hasSubcategories = children.isNotEmpty;
      final isExpanded = _expandedCategoryIds.contains(cb.categoryId);
      final childBalancesMap = {for (final c in cb.children) c.categoryId: c.balance};
      final subAllocMap = ref.watch(categoryAllocationsProvider(cb.categoryId)).value ?? {};

      cards.add(
        Container(
          margin: const EdgeInsets.only(bottom: 11),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(21),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(21),
            child: InkWell(
              borderRadius: BorderRadius.circular(21),
              onTap: node != null
                  ? () => Navigator.of(context).push(
                        BucketDetailScreen.route(
                          node: node,
                          color: color,
                          icon: icon,
                          subtitle: '$percent% of income',
                          percentageBasisPoints: slice?.basisPoints ?? 0,
                        ),
                      )
                  : null,
              child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.24),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Center(
                            child: CategoryIconHelper.buildWidget(
                              rawIcon: customIcons[cb.categoryId],
                              categoryName: cb.categoryName,
                              fallbackIcon: icon,
                              size: 21,
                              color: ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      cb.categoryName,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: ink,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (hasSubcategories) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF1F3EE),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '${children.length} sub',
                                        style: const TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                          color: ink,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$percent% of income',
                                style: const TextStyle(
                                  color: grey,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              _formatAmount(cb.balance, currency),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            const Text(
                              'AVAILABLE',
                              style: TextStyle(
                                fontSize: 8,
                                color: grey,
                                letterSpacing: 0.8,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        if (hasSubcategories) ...[
                          const SizedBox(width: 4),
                          IconButton(
                            icon: Icon(
                              isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                              color: grey,
                              size: 22,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () {
                              setState(() {
                                if (isExpanded) {
                                  _expandedCategoryIds.remove(cb.categoryId);
                                } else {
                                  _expandedCategoryIds.add(cb.categoryId);
                                }
                              });
                            },
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 5,
                              backgroundColor: const Color(0xFFF0F1ED),
                              valueColor: AlwaysStoppedAnimation(color),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '${_formatAmount(spentAmount, currency)} spent',
                          style: const TextStyle(
                            fontSize: 9,
                            color: grey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (hasSubcategories && isExpanded) ...[
                const Divider(height: 1, color: Color(0xFFECEEE9)),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFAFAF8),
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(21)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'SUBCATEGORIES',
                            style: TextStyle(
                              fontSize: 9,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w800,
                              color: grey,
                            ),
                          ),
                          Text(
                            '${children.length} total',
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: grey,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...children.map((child) {
                        final childId = child.entity.category.id;
                        final childSpent = spendingMap[childId] ?? 0;
                        final childBalance = childBalancesMap[childId] ?? 0;
                        final bp = subAllocMap[childId] ?? (10000 ~/ children.length);
                        final pctStr = '${(bp / 100).toStringAsFixed(0)}%';
                        final childAllocatedMinor = (parentAllocatedMinor * bp) ~/ 10000;
                        int displayAmount = childBalance;
                        if (displayAmount == 0 && childAllocatedMinor > 0) {
                          displayAmount = (childAllocatedMinor - childSpent).clamp(0, 1 << 62).toInt();
                        }

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: Center(
                                  child: CategoryIconHelper.buildWidget(
                                    rawIcon: customIcons[childId],
                                    categoryName: child.entity.category.name,
                                    fallbackIcon: Icons.subdirectory_arrow_right_rounded,
                                    size: 13,
                                    color: grey,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        child.entity.category.name,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: ink,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFECEEE9),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        pctStr,
                                        style: const TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                          color: ink,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    _formatAmount(displayAmount, currency),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: ink,
                                    ),
                                  ),
                                  if (childSpent > 0)
                                    Text(
                                      '${_formatAmount(childSpent, currency)} spent',
                                      style: const TextStyle(
                                        fontSize: 9,
                                        color: grey,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

    return cards;
  }

  // ─── Activity Section ──────────────────────────────────────────────────────

  Widget _buildActivitySection(BuildContext context, WidgetRef ref, String currency) {
    final recent = widget.state.recentActivity;

    return Column(
      children: [
        _buildSectionHeader(
          'Recent activity',
          'SEE ALL',
          () {
            ref.read(activitySubTabProvider.notifier).setSubTab(0);
            MainShell.switchToTab(context, 1, onNavigateTo: widget.onNavigateTo);
          },
        ),
        const SizedBox(height: 14),
        if (recent.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: const Text(
              'No transactions recorded yet.',
              style: TextStyle(color: grey, fontSize: 13),
            ),
          )
        else
          ...recent.map((tx) {
            final isIncome = tx.type == TransactionType.income;
            final isExpense = tx.type == TransactionType.expense;

            final sign = isIncome ? '+' : (isExpense ? '-' : '');
            final amountColor = isIncome ? const Color(0xFF579C35) : ink;
            final amountStr = '$sign ${_formatAmount(tx.amountMinorUnits, currency)}';

            final dateStr = _formatRelativeDate(tx.date);
            final categoryName = tx.destinationName ?? tx.sourceName ?? (isIncome ? 'Income' : 'General');
            final subtitle = '$dateStr · $categoryName';

            final icon = isIncome
                ? Icons.account_balance_wallet_outlined
                : (isExpense
                    ? _getCategoryIcon(categoryName)
                    : Icons.swap_horiz_rounded);

            return InkWell(
              onTap: () => TransactionDetailSheet.show(context, tx),
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  children: [
                    Container(
                      width: 43,
                      height: 43,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.02),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Center(
                        child: CategoryIconHelper.buildWidget(
                          categoryName: categoryName,
                          fallbackIcon: icon,
                          size: 19,
                          color: ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tx.title?.isNotEmpty == true ? tx.title! : categoryName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 10,
                              color: grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      amountStr,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: amountColor,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  // ─── Helpers ───────────────────────────────────────────────────────────────

  String _formatAmount(int minorUnits, String currency) {
    final symbol = _resolveCurrencySymbol(currency);
    final value = (minorUnits / 100.0).round();
    final reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    final formatted = value.abs().toString().replaceAllMapped(reg, (m) => '${m[1]},');
    if (value < 0) return '-$symbol$formatted';
    return '$symbol$formatted';
  }

  String _resolveCurrencySymbol(String code) {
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
        return code.length <= 3 ? '$code ' : '₹';
    }
  }

  String _formatRelativeDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final txDate = DateTime(date.year, date.month, date.day);

    if (txDate == today) return 'Today';
    if (txDate == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return DateFormat('d MMM').format(date);
  }

  Color _getCategoryColor(String name, int index) {
    return CategoryIconHelper.getCategoryColor(name, index);
  }

  IconData _getCategoryIcon(String name) {
    return CategoryIconHelper.getFallbackIcon(name);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Distribution Donut Painter
// ─────────────────────────────────────────────────────────────────────────────

class _DistributionItem {
  final String name;
  final double percent;
  final Color color;

  const _DistributionItem({
    required this.name,
    required this.percent,
    required this.color,
  });
}

class _DistributionChartPainter extends CustomPainter {
  final List<_DistributionItem> items;

  _DistributionChartPainter(this.items);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    const stroke = 12.0;

    if (items.isEmpty) {
      final fallbackPaint = Paint()
        ..color = const Color(0xFFE5E7EB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke;
      canvas.drawCircle(center, size.width / 2 - stroke / 2, fallbackPaint);
      return;
    }

    double start = -1.5708; // -pi / 2 (starts from top 12 o'clock)

    for (final item in items) {
      final sweep = (item.percent / 100) * 6.283185;
      if (sweep <= 0) continue;

      final paint = Paint()
        ..color = item.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(
          center: center,
          radius: size.width / 2 - stroke / 2,
        ),
        start,
        sweep > 0.04 ? sweep - 0.025 : sweep,
        false,
        paint,
      );

      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DistributionChartPainter oldDelegate) => true;
}

// ─────────────────────────────────────────────────────────────────────────────
// Add Transaction Modal Sheet
// ─────────────────────────────────────────────────────────────────────────────

class _AddTransactionActionSheet extends StatelessWidget {
  const _AddTransactionActionSheet();

  static const Color ink = DashboardScreen.ink;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 34),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFE5E7EB),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'New Transaction',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: ink,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Choose how you want to record money movement',
            style: TextStyle(fontSize: 13, color: DashboardScreen.grey),
          ),
          const SizedBox(height: 22),
          _buildActionTile(
            context,
            icon: Icons.south_west_rounded,
            color: const Color(0xFFB9F36B),
            title: 'Add Income',
            subtitle: 'Deposit money and automatically split across buckets',
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const IncomeScreen()));
            },
          ),
          const SizedBox(height: 12),
          _buildActionTile(
            context,
            icon: Icons.north_east_rounded,
            color: const Color(0xFFFF8B8B),
            title: 'Add Expense',
            subtitle: 'Spend money from a specific allocation bucket',
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExpenseScreen()));
            },
          ),
          const SizedBox(height: 12),
          _buildActionTile(
            context,
            icon: Icons.swap_horiz_rounded,
            color: const Color(0xFF9CC8FF),
            title: 'Transfer Funds',
            subtitle: 'Move money between two internal buckets',
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TransferScreen()));
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActionTile(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF9FAF8),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE5E7EB), width: 1),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: ink, size: 22),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: DashboardScreen.grey,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: DashboardScreen.grey),
          ],
        ),
      ),
    );
  }
}
