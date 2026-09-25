import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../providers/statistics_providers.dart';
import '../../components/app_balance_display.dart';
import '../../components/app_loading_state.dart';
import '../../components/app_empty_state.dart';
import '../../../core/services/balance_service.dart';

class StatisticsScreen extends ConsumerWidget {
  const StatisticsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(timeRangeProvider);
    final statsAsync = ref.watch(statisticsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F11),
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-0.2, -0.6),
            radius: 1.3,
            colors: isDark
                ? const [Color(0xFF1E40AF), Color(0xFF0F0F11)]
                : [context.appColors.primaryAction.withValues(alpha: 0.1), const Color(0xFF0F0F11)],
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildAppBar(context),
              _buildTimeRangeSelector(context, ref, range, isDark),
              const SizedBox(height: 16),
              Expanded(
                child: statsAsync.when(
                  loading: () => const AppLoadingState(),
                  error: (e, _) => Center(child: Text('Error: $e', style: const TextStyle(color: Colors.white))),
                  data: (stats) {
                    return ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        _buildSummaryCard(context, stats, isDark),
                        const SizedBox(height: 32),
                        const Text(
                          'Spending by Category',
                          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 20),
                        if (stats.expenseByCategory.isEmpty)
                          const AppEmptyState(
                            icon: Icons.pie_chart_outline,
                            title: 'No expenses',
                            subtitle: 'No expenses recorded in this period.',
                          )
                        else
                          ...stats.expenseByCategory.map((c) => _buildCategoryBar(context, c, stats.totalExpensesMinorUnits, isDark)),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFF1C1C1E),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
              ),
              child: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 16),
            ),
          ),
          const SizedBox(width: 16),
          const Text(
            'Statistics',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeRangeSelector(BuildContext context, WidgetRef ref, TimeRange current, bool isDark) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: TimeRange.values.map((r) {
          final isSelected = r == current;
          final name = r.name.replaceAllMapped(RegExp(r'[A-Z]'), (m) => ' ${m.group(0)}').trim();
          final displayName = name[0].toUpperCase() + name.substring(1);
          
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(
                displayName,
                style: TextStyle(
                  color: isSelected ? Colors.black : Colors.white70,
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              selected: isSelected,
              showCheckmark: false,
              onSelected: (_) => ref.read(timeRangeProvider.notifier).setRange(r),
              backgroundColor: isDark ? Colors.white.withValues(alpha: 0.05) : context.appColors.surface.withValues(alpha: 0.1),
              selectedColor: const Color(0xFF34D399),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: isSelected ? Colors.transparent : Colors.white.withValues(alpha: 0.1)),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSummaryCard(BuildContext context, StatisticsState stats, bool isDark) {
    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF151E2E) : context.appColors.surfaceElevated,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.06) : context.appColors.border),
            ),
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Income', style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                AppBalanceDisplay(
                  minorUnits: stats.totalIncomeMinorUnits,
                  valueStyle: const TextStyle(color: Color(0xFF34D399), fontSize: 24, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF151E2E) : context.appColors.surfaceElevated,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.06) : context.appColors.border),
            ),
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Expenses', style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                AppBalanceDisplay(
                  minorUnits: stats.totalExpensesMinorUnits,
                  valueStyle: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryBar(BuildContext context, CategorySpending spending, int totalExpenses, bool isDark) {
    final ratio = totalExpenses > 0 ? (spending.totalAmountMinorUnits / totalExpenses).clamp(0.0, 1.0) : 0.0;
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  spending.categoryName, 
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  AppBalanceDisplay(
                    minorUnits: spending.totalAmountMinorUnits,
                    valueStyle: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${(ratio * 100).toStringAsFixed(0)}%',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            height: 12,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF2C2C2E) : context.appColors.border,
              borderRadius: BorderRadius.circular(6),
            ),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: ratio,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF7C6FFB), Color(0xFF9F94FF)]),
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: [
                    BoxShadow(color: const Color(0xFF7C6FFB).withValues(alpha: 0.4), blurRadius: 6, offset: const Offset(0, 2))
                  ]
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
