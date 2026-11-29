import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/balance_service.dart';
import '../../providers/settings_providers.dart';
import '../../providers/statistics_providers.dart';
import '../../providers/transaction_providers.dart';
import '../main_shell.dart';

/// Redesigned Insights screen (also accessible as StatisticsScreen).
class StatisticsScreen extends ConsumerStatefulWidget {
  final ValueChanged<int>? onNavigateTo;
  final bool isEmbeddedInShell;

  const StatisticsScreen({
    super.key,
    this.onNavigateTo,
    this.isEmbeddedInShell = false,
  });

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

typedef InsightsScreen = StatisticsScreen;

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  static const Color ink = InsightsContent.ink;
  static const Color muted = InsightsContent.muted;
  static const Color border = InsightsContent.border;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: InsightsContent.canvas,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
                child: const InsightsContent(showHeader: true),
              ),
            ),
            if (!widget.isEmbeddedInShell) _bottomNav(),
          ],
        ),
      ),
    );
  }

  Widget _bottomNav() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _navItem(Icons.home_rounded, 'Home', 0),
              _navItem(Icons.receipt_long_rounded, 'Activity', 1),
              _navItem(Icons.pie_chart_rounded, 'Buckets', 2),
              _navItem(Icons.flag_rounded, 'Goals', 3),
              _navItem(Icons.person_rounded, 'Profile', 4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(IconData icon, String label, int index) {
    return GestureDetector(
      onTap: () => MainShell.switchToTab(context, index, onNavigateTo: widget.onNavigateTo),
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 21, color: muted),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: muted,
            ),
          ),
        ],
      ),
    );
  }
}

class InsightsContent extends ConsumerWidget {
  final bool showHeader;

  const InsightsContent({
    super.key,
    this.showHeader = false,
  });

  static const Color ink = Color(0xFF151713);
  static const Color canvas = Color(0xFFF6F7F3);
  static const Color lime = Color(0xFFB9F36B);
  static const Color muted = Color(0xFF858A80);
  static const Color border = Color(0xFFECEEE8);

  static const List<Color> categoryPalette = [
    Color(0xFF7B91D5),
    Color(0xFFE5A65C),
    Color(0xFF70A88A),
    Color(0xFF9B80C9),
    Color(0xFFF27A7A),
    Color(0xFFB9F36B),
  ];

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentRange = ref.watch(timeRangeProvider);
    final statsAsync = ref.watch(statisticsProvider);
    final trendAsync = ref.watch(monthlyTrendProvider);
    final history = ref.watch(transactionHistoryProvider).value ?? [];
    final currencyCode = ref.watch(primaryCurrencyProvider).asData?.value ?? 'INR';
    final currencySymbol = _currencySymbol(currencyCode);

    return statsAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator(color: ink)),
      ),
      error: (err, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Text('Error loading insights: $err')),
      ),
      data: (stats) {
        final trends = trendAsync.asData?.value ?? [];

        // Compute average transaction and count from history
        final expenseEntries = history.where((e) => e.type.index == 1).toList();
        final expenseCount = expenseEntries.length;
        final avgMinor = expenseCount > 0
            ? (stats.totalExpensesMinorUnits ~/ expenseCount)
            : 0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showHeader) ...[
              _header(context),
              const SizedBox(height: 29),
            ],
            _intro(),
            const SizedBox(height: 21),
            _periodSelector(ref, currentRange),
            const SizedBox(height: 19),
            _overviewCard(stats, currencySymbol),
            const SizedBox(height: 26),
            _sectionTitle('Spending breakdown', 'By bucket'),
            const SizedBox(height: 15),
            _spendingCard(stats, currencySymbol),
            const SizedBox(height: 25),
            _sectionTitle('Monthly trend', 'Last 6 months'),
            const SizedBox(height: 15),
            _trendCard(trends),
            const SizedBox(height: 25),
            _sectionTitle('Spending highlights', _rangeTitle(currentRange)),
            const SizedBox(height: 14),
            _highlightCard(stats, avgMinor, expenseCount, currencySymbol),
          ],
        );
      },
    );
  }

  String _rangeTitle(TimeRange range) {
    switch (range) {
      case TimeRange.thisWeek:
        return 'This week';
      case TimeRange.thisMonth:
        return 'This month';
      case TimeRange.threeMonths:
        return '3 months';
      case TimeRange.thisYear:
        return 'This year';
      case TimeRange.lastMonth:
        return 'Last month';
      case TimeRange.allTime:
        return 'All time';
    }
  }

  Widget _header(BuildContext context) {
    final canPop = Navigator.canPop(context);
    return Row(
      children: [
        if (canPop) ...[
          _iconButton(
            Icons.arrow_back_rounded,
            onTap: () => Navigator.maybePop(context),
          ),
          const SizedBox(width: 10),
        ],
        const Text(
          'alloc',
          style: TextStyle(
            color: ink,
            fontSize: 29,
            fontWeight: FontWeight.w900,
            letterSpacing: -1.7,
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
        _iconButton(
          Icons.ios_share_rounded,
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Insights report ready to export')),
            );
          },
        ),
      ],
    );
  }

  Widget _intro() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Your insights',
          style: TextStyle(
            color: ink,
            fontSize: 31,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.2,
          ),
        ),
        SizedBox(height: 7),
        Text(
          'Understand your money. Make better decisions.',
          style: TextStyle(color: muted, fontSize: 13),
        ),
      ],
    );
  }

  Widget _periodSelector(WidgetRef ref, TimeRange current) {
    final periods = [
      ('This week', TimeRange.thisWeek),
      ('This month', TimeRange.thisMonth),
      ('3 months', TimeRange.threeMonths),
      ('This year', TimeRange.thisYear),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: periods.map((p) {
          final selected = current == p.$2;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => ref.read(timeRangeProvider.notifier).setRange(p.$2),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? ink : Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: selected ? ink : const Color(0xFFE7E9E2),
                  ),
                ),
                child: Text(
                  p.$1,
                  style: TextStyle(
                    color: selected ? Colors.white : muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _overviewCard(StatisticsState stats, String currencySymbol) {
    final income = stats.totalIncomeMinorUnits;
    final expenses = stats.totalExpensesMinorUnits;
    final net = income - expenses;
    final isPositive = net >= 0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ink,
        borderRadius: BorderRadius.circular(25),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'CASH FLOW OVERVIEW',
            style: TextStyle(
              color: Colors.white60,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 19),
          Row(
            children: [
              Expanded(
                child: _FlowValue(
                  label: 'Income',
                  amount: _formatAmount(income, currencySymbol),
                  color: lime,
                  icon: Icons.arrow_downward_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _FlowValue(
                  label: 'Expenses',
                  amount: _formatAmount(expenses, currencySymbol),
                  color: const Color(0xFFFFB4A8),
                  icon: Icons.arrow_upward_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Container(height: 1, color: Colors.white12),
          const SizedBox(height: 17),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Net cash flow',
                      style: TextStyle(color: Colors.white60, fontSize: 11),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      (isPositive ? '+' : '') + _formatAmount(net, currencySymbol),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: BoxDecoration(
                  color: isPositive ? lime.withOpacity(0.13) : const Color(0xFFFFB4A8).withOpacity(0.13),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Icon(
                      isPositive ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                      color: isPositive ? lime : const Color(0xFFFFB4A8),
                      size: 15,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isPositive ? 'Positive' : 'Deficit',
                      style: TextStyle(
                        color: isPositive ? lime : const Color(0xFFFFB4A8),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, String trailing) {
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
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _spendingCard(StatisticsState stats, String currencySymbol) {
    final categories = stats.expenseByCategory;
    final total = stats.totalExpensesMinorUnits;

    final values = <double>[];
    for (final c in categories) {
      if (total > 0) {
        values.add(c.totalAmountMinorUnits / total);
      }
    }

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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatAmount(total, currencySymbol),
                      style: const TextStyle(
                        color: ink,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Total expenses',
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 90,
                height: 90,
                child: CustomPaint(
                  painter: _DonutPainter(
                    values: values,
                    colors: categoryPalette,
                  ),
                  child: Center(
                    child: Text(
                      '${categories.length}',
                      style: const TextStyle(
                        color: ink,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(color: border, height: 1),
          const SizedBox(height: 17),
          if (categories.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No expenses recorded in this period',
                style: TextStyle(color: muted, fontSize: 12),
              ),
            )
          else
            for (int i = 0; i < categories.length; i++) ...[
              _spendingRow(
                color: categoryPalette[i % categoryPalette.length],
                title: categories[i].categoryName,
                amount: _formatAmount(categories[i].totalAmountMinorUnits, currencySymbol),
                percent: total > 0
                    ? '${((categories[i].totalAmountMinorUnits / total) * 100).round()}%'
                    : '0%',
                last: i == categories.length - 1,
              ),
            ],
        ],
      ),
    );
  }

  Widget _spendingRow({
    required Color color,
    required String title,
    required String amount,
    required String percent,
    bool last = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 15),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: ink,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            amount,
            style: const TextStyle(
              color: ink,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 13),
          SizedBox(
            width: 35,
            child: Text(
              percent,
              textAlign: TextAlign.end,
              style: const TextStyle(color: muted, fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }

  Widget _trendCard(List<MonthlyTrendItem> trends) {
    // Determine the max amount among trends for scaling
    int maxAmount = 1;
    for (final t in trends) {
      if (t.incomeMinorUnits > maxAmount) maxAmount = t.incomeMinorUnits;
      if (t.expensesMinorUnits > maxAmount) maxAmount = t.expensesMinorUnits;
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(17, 18, 17, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              _LegendDot(color: ink, label: 'Income'),
              SizedBox(width: 17),
              _LegendDot(color: lime, label: 'Expenses'),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 145,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: trends.map((bar) {
                final incomeFactor = (bar.incomeMinorUnits / maxAmount).clamp(0.04, 1.0);
                final expenseFactor = (bar.expensesMinorUnits / maxAmount).clamp(0.04, 1.0);

                return Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      height: 112,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _chartBar(incomeFactor, ink),
                          const SizedBox(width: 4),
                          _chartBar(expenseFactor, lime),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      bar.monthLabel,
                      style: const TextStyle(color: muted, fontSize: 10),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chartBar(double factor, Color color) {
    return Container(
      width: 11,
      height: 112 * factor,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(5),
        ),
      ),
    );
  }

  Widget _highlightCard(
    StatisticsState stats,
    int avgExpenseMinor,
    int expenseCount,
    String currencySymbol,
  ) {
    final largestCategory = stats.expenseByCategory.isNotEmpty
        ? stats.expenseByCategory.first.categoryName
        : 'None';
    final largestAmount = stats.expenseByCategory.isNotEmpty
        ? _formatAmount(stats.expenseByCategory.first.totalAmountMinorUnits, currencySymbol)
        : _formatAmount(0, currencySymbol);

    final unspentMinor = stats.totalIncomeMinorUnits > stats.totalExpensesMinorUnits
        ? stats.totalIncomeMinorUnits - stats.totalExpensesMinorUnits
        : 0;

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          _highlightRow(
            Icons.shopping_bag_outlined,
            'Largest expense category',
            largestCategory,
            largestAmount,
          ),
          const SizedBox(height: 16),
          _highlightRow(
            Icons.receipt_long_outlined,
            'Average transaction',
            'Across $expenseCount ${expenseCount == 1 ? 'expense' : 'expenses'}',
            _formatAmount(avgExpenseMinor, currencySymbol),
          ),
          const SizedBox(height: 16),
          _highlightRow(
            Icons.account_balance_wallet_outlined,
            'Income not spent',
            'Remaining in buckets',
            _formatAmount(unspentMinor, currencySymbol),
          ),
        ],
      ),
    );
  }

  Widget _highlightRow(
    IconData icon,
    String title,
    String subtitle,
    String value,
  ) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFFF0F2EC),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: ink, size: 19),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(color: muted, fontSize: 10),
              ),
            ],
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: ink,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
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
          child: Icon(icon, color: ink, size: 19),
        ),
      ),
    );
  }
}

class _FlowValue extends StatelessWidget {
  final String label;
  final String amount;
  final Color color;
  final IconData icon;

  const _FlowValue({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 15),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(color: Colors.white60, fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          amount,
          style: TextStyle(
            color: color,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: _StatisticsScreenState.muted,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;

  _DonutPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: 37);

    final background = Paint()
      ..color = const Color(0xFFEFF1EB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10;

    canvas.drawCircle(center, 37, background);

    if (values.isEmpty) return;

    double start = -1.5708;
    const total = 6.28318;

    for (int i = 0; i < values.length; i++) {
      final sweep = total * values[i];
      if (sweep <= 0.001) continue;
      final paint = Paint()
        ..color = colors[i % colors.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(rect, start, sweep > 0.04 ? sweep - 0.035 : sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.colors != colors;
}
