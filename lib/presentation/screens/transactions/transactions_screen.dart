import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/transaction.dart';
import '../../../core/services/transaction_service.dart';
import '../../providers/settings_providers.dart';
import '../../providers/transaction_providers.dart';
import '../main_shell.dart';
import '../statistics/statistics_screen.dart';
import 'transaction_detail_sheet.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  final ValueChanged<int>? onNavigateTo;
  final bool isEmbeddedInShell;

  const TransactionsScreen({
    super.key,
    this.onNavigateTo,
    this.isEmbeddedInShell = false,
  });

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  static const Color ink = Color(0xFF101110);
  static const Color lime = Color(0xFFB9F36B);
  static const Color bg = Color(0xFFF6F7F4);
  static const Color muted = Color(0xFF92958F);

  final List<String> _filterLabels = ['All', 'Income', 'Expenses', 'Transfers'];
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(transactionSearchQueryProvider);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  String _formatCurrency(int minorUnits, String currencySymbol) {
    final format = NumberFormat.currency(
      symbol: currencySymbol,
      decimalDigits: 0,
    );
    return format.format(minorUnits / 100);
  }

  int _filterToIndex(TransactionFilter filter) {
    switch (filter) {
      case TransactionFilter.all:
        return 0;
      case TransactionFilter.income:
        return 1;
      case TransactionFilter.expense:
        return 2;
      case TransactionFilter.transfer:
        return 3;
    }
  }

  TransactionFilter _indexToFilter(int index) {
    switch (index) {
      case 1:
        return TransactionFilter.income;
      case 2:
        return TransactionFilter.expense;
      case 3:
        return TransactionFilter.transfer;
      case 0:
      default:
        return TransactionFilter.all;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeSubTab = ref.watch(activitySubTabProvider);
    final historyAsync = ref.watch(filteredTransactionHistoryProvider);
    final summary = ref.watch(monthlyTransactionSummaryProvider);
    final currentFilter = ref.watch(transactionFilterProvider);
    final selectedFilterIndex = _filterToIndex(currentFilter);
    final currencySymbol = ref.watch(primaryCurrencyProvider).value ?? '₹';

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 30),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _buildHeader(context, activeSubTab),
                  const SizedBox(height: 18),
                  _buildSubTabSwitcher(activeSubTab),
                  const SizedBox(height: 24),
                  if (activeSubTab == 0) ...[
                    _buildTitle(),
                    const SizedBox(height: 22),
                    _buildMonthlySummary(summary, currencySymbol),
                    const SizedBox(height: 20),
                    _buildFilters(selectedFilterIndex),
                    const SizedBox(height: 26),
                    ..._buildGroupedTransactions(historyAsync, currencySymbol),
                  ] else ...[
                    const InsightsContent(showHeader: false),
                  ],
                ]),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: (widget.isEmbeddedInShell || widget.onNavigateTo != null)
          ? null
          : _buildBottomBar(context),
    );
  }

  Widget _buildSubTabSwitcher(int activeSubTab) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (activeSubTab != 0) {
                  ref.read(activitySubTabProvider.notifier).setSubTab(0);
                }
              },
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: activeSubTab == 0 ? ink : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.receipt_long_rounded,
                      size: 16,
                      color: activeSubTab == 0 ? Colors.white : muted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Activity',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: activeSubTab == 0 ? FontWeight.w800 : FontWeight.w600,
                        color: activeSubTab == 0 ? Colors.white : muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (activeSubTab != 1) {
                  ref.read(activitySubTabProvider.notifier).setSubTab(1);
                }
              },
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: activeSubTab == 1 ? ink : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.insights_rounded,
                      size: 16,
                      color: activeSubTab == 1 ? Colors.white : muted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Insights',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: activeSubTab == 1 ? FontWeight.w800 : FontWeight.w600,
                        color: activeSubTab == 1 ? Colors.white : muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, int activeSubTab) {
    return Row(
      children: [
        const Text(
          'alloc',
          style: TextStyle(
            fontSize: 29,
            fontWeight: FontWeight.w900,
            letterSpacing: -1.7,
            color: ink,
          ),
        ),
        const Text(
          '.',
          style: TextStyle(
            color: Color(0xFF79B93B),
            fontSize: 29,
            fontWeight: FontWeight.w900,
          ),
        ),
        const Spacer(),
        if (activeSubTab == 0) ...[
          _buildIconButton(
            Icons.download_outlined,
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Activity export is being prepared...'),
                  duration: Duration(seconds: 2),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildIconButton(IconData icon, {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(icon, size: 21, color: ink),
      ),
    );
  }

  Widget _buildTitle() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'YOUR MONEY MOVES',
          style: TextStyle(
            color: muted,
            fontSize: 10,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Activity',
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w900,
            letterSpacing: -1.3,
            color: ink,
          ),
        ),
        SizedBox(height: 5),
        Text(
          'Every transaction, all in one place.',
          style: TextStyle(color: muted, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildMonthlySummary(MonthlyTransactionSummary summary, String currencySymbol) {
    final now = DateTime.now();
    final monthName = DateFormat('MMMM').format(now).toUpperCase();

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: ink,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: ink.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$monthName OVERVIEW',
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.3,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            _formatCurrency(summary.totalIncome, currencySymbol),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Total income',
            style: TextStyle(color: Colors.white54, fontSize: 11),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              _buildSummaryMetric(
                Icons.arrow_upward_rounded,
                'Income',
                _formatCurrency(summary.totalIncome, currencySymbol),
                lime,
              ),
              const Spacer(),
              _buildSummaryMetric(
                Icons.arrow_downward_rounded,
                'Expenses',
                _formatCurrency(summary.totalExpense, currencySymbol),
                const Color(0xFFFFAFC1),
              ),
              const Spacer(),
              _buildSummaryMetric(
                Icons.swap_horiz_rounded,
                'Transfers',
                _formatCurrency(summary.totalTransfer, currencySymbol),
                const Color(0xFFFFD28C),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryMetric(
    IconData icon,
    String label,
    String amount,
    Color color,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 14),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          amount,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, color: muted, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: (value) {
                ref.read(transactionSearchQueryProvider.notifier).setQuery(value);
              },
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
              decoration: const InputDecoration(
                hintText: 'Search transactions...',
                hintStyle: TextStyle(
                  color: muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (_searchController.text.isNotEmpty)
            GestureDetector(
              onTap: () {
                _searchController.clear();
                ref.read(transactionSearchQueryProvider.notifier).setQuery('');
                setState(() {});
              },
              child: const Icon(Icons.close_rounded, size: 18, color: muted),
            )
          else
            const Icon(Icons.tune_rounded, size: 20, color: ink),
        ],
      ),
    );
  }

  Widget _buildFilters(int selectedIndex) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: List.generate(_filterLabels.length, (index) {
          final active = selectedIndex == index;

          return GestureDetector(
            onTap: () {
              ref
                  .read(transactionFilterProvider.notifier)
                  .setFilter(_indexToFilter(index));
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              margin: const EdgeInsets.only(right: 9),
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 11,
              ),
              decoration: BoxDecoration(
                color: active ? ink : Colors.white,
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                _filterLabels[index],
                style: TextStyle(
                  color: active ? Colors.white : ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  List<Widget> _buildGroupedTransactions(
    AsyncValue<List<TransactionHistoryEntry>> historyAsync,
    String currencySymbol,
  ) {
    return historyAsync.when(
      data: (transactions) {
        if (transactions.isEmpty) {
          return [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
              margin: const EdgeInsets.only(top: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Column(
                children: [
                  Icon(Icons.receipt_long_outlined, size: 42, color: muted),
                  SizedBox(height: 14),
                  Text(
                    'No transactions found',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Try adjusting your filters or search keywords.',
                    style: TextStyle(color: muted, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ];
        }

        // Group transactions by date
        final grouped = <DateTime, List<TransactionHistoryEntry>>{};
        for (final entry in transactions) {
          final dateKey = DateTime(entry.date.year, entry.date.month, entry.date.day);
          grouped.putIfAbsent(dateKey, () => []).add(entry);
        }

        final sortedDates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
        final widgets = <Widget>[];

        for (final date in sortedDates) {
          final entries = grouped[date]!;
          final headerLabels = _getDateHeaderLabels(date);

          widgets.add(_buildDateHeader(headerLabels.$1, headerLabels.$2));
          for (final entry in entries) {
            widgets.add(_buildTransactionCard(entry, currencySymbol));
          }
          widgets.add(const SizedBox(height: 12));
        }

        widgets.add(_buildEndNote());
        return widgets;
      },
      loading: () => [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: CircularProgressIndicator(color: ink, strokeWidth: 2),
          ),
        ),
      ],
      error: (err, _) => [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 30),
          child: Center(
            child: Text(
              'Error loading activity: $err',
              style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            ),
          ),
        ),
      ],
    );
  }

  (String, String) _getDateHeaderLabels(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final fullDate = DateFormat('d MMMM yyyy').format(date).toUpperCase();

    if (date == today) {
      return ('TODAY', fullDate);
    } else if (date == yesterday) {
      return ('YESTERDAY', fullDate);
    } else {
      final shortDate = DateFormat('d MMMM').format(date).toUpperCase();
      return (shortDate, fullDate);
    }
  }

  Widget _buildDateHeader(String title, String date) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: .8,
              color: ink,
            ),
          ),
          const Spacer(),
          Text(
            date,
            style: const TextStyle(
              fontSize: 9,
              color: muted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionCard(
    TransactionHistoryEntry entry,
    String currencySymbol,
  ) {
    final isIncome = entry.type == TransactionType.income;
    final isTransfer = entry.type == TransactionType.transfer;

    final (icon, iconColor) = _getVisualsForEntry(entry);
    final formattedTime = DateFormat('hh:mm a').format(entry.date);

    String title = entry.title?.trim().isNotEmpty == true
        ? entry.title!
        : (isIncome
            ? 'Income'
            : isTransfer
                ? 'Transfer'
                : (entry.destinationName ?? 'Expense'));

    String subtitle;
    if (isTransfer) {
      subtitle = '${entry.sourceName ?? "Backup"} → ${entry.destinationName ?? "Necessary"} · $formattedTime';
    } else if (isIncome) {
      subtitle = '${entry.destinationName ?? entry.sourceName ?? "Salary"} · $formattedTime';
    } else {
      subtitle = '${entry.destinationName ?? entry.sourceName ?? "Necessary"} · $formattedTime';
    }

    String amountStr;
    if (isIncome) {
      amountStr = '+ ${_formatCurrency(entry.amountMinorUnits, currencySymbol)}';
    } else if (isTransfer) {
      amountStr = _formatCurrency(entry.amountMinorUnits, currencySymbol);
    } else {
      amountStr = '- ${_formatCurrency(entry.amountMinorUnits, currencySymbol)}';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        child: InkWell(
          onTap: () => TransactionDetailSheet.show(context, entry),
          borderRadius: BorderRadius.circular(19),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  height: 44,
                  width: 44,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.23),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, size: 21, color: ink),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: ink,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 10,
                          color: muted,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  amountStr,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: isIncome
                        ? const Color(0xFF579C35)
                        : ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  (IconData, Color) _getVisualsForEntry(TransactionHistoryEntry entry) {
    if (entry.type == TransactionType.income) {
      return (Icons.account_balance_wallet_outlined, lime);
    }
    if (entry.type == TransactionType.transfer) {
      return (Icons.swap_horiz_rounded, const Color(0xFFFFD28C));
    }

    final lowerTitle = (entry.title ?? '').toLowerCase();
    final lowerDest = (entry.destinationName ?? '').toLowerCase();

    if (lowerTitle.contains('groc') || lowerDest.contains('food') || lowerDest.contains('dining') || lowerDest.contains('restaurant')) {
      return (Icons.restaurant_outlined, const Color(0xFFB9F36B));
    }
    if (lowerTitle.contains('charit') || lowerDest.contains('give') || lowerTitle.contains('donat')) {
      return (Icons.volunteer_activism_outlined, const Color(0xFFFFAFC1));
    }
    if (lowerTitle.contains('saving') || lowerDest.contains('invest') || lowerDest.contains('goal')) {
      return (Icons.account_balance_wallet_outlined, const Color(0xFF9CC8FF));
    }

    return (Icons.shopping_bag_outlined, const Color(0xFFFFAFC1));
  }

  Widget _buildEndNote() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            Icon(Icons.check_circle_outline, color: muted, size: 22),
            SizedBox(height: 8),
            Text(
              'You are all caught up',
              style: TextStyle(
                color: muted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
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
              _buildNavItem(Icons.home_outlined, 'Home', false, () {
                MainShell.switchToTab(context, 0, onNavigateTo: widget.onNavigateTo);
              }),
              _buildNavItem(Icons.receipt_long_rounded, 'Activity', true, () {}),
              _buildNavItem(Icons.pie_chart_outline_rounded, 'Buckets', false, () {
                MainShell.switchToTab(context, 2, onNavigateTo: widget.onNavigateTo);
              }),
              _buildNavItem(Icons.flag_outlined, 'Goals', false, () {
                MainShell.switchToTab(context, 3, onNavigateTo: widget.onNavigateTo);
              }),
              _buildNavItem(Icons.person_outline_rounded, 'Profile', false, () {
                MainShell.switchToTab(context, 4, onNavigateTo: widget.onNavigateTo);
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    IconData icon,
    String label,
    bool active,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: active ? ink : muted,
            size: 22,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: active ? ink : muted,
              fontWeight: active ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
