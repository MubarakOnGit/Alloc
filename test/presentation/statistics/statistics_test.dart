import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:alloc/core/services/balance_service.dart';
import 'package:alloc/presentation/providers/settings_providers.dart';
import 'package:alloc/presentation/providers/statistics_providers.dart';
import 'package:alloc/presentation/providers/transaction_providers.dart';
import 'package:alloc/presentation/screens/statistics/statistics_screen.dart';

void main() {
  Widget createWidgetUnderTest({
    required StatisticsState stats,
    List<MonthlyTrendItem> trends = const [],
  }) {
    return ProviderScope(
      overrides: [
        statisticsProvider.overrideWith((ref) async => stats),
        monthlyTrendProvider.overrideWith((ref) async => trends),
        transactionHistoryProvider.overrideWith((ref) => Stream.value([])),
        primaryCurrencyProvider.overrideWith((ref) async => 'INR'),
      ],
      child: const MaterialApp(
        home: StatisticsScreen(isEmbeddedInShell: true),
      ),
    );
  }

  testWidgets('StatisticsScreen renders empty state when no expenses exist', (tester) async {
    final emptyStats = StatisticsState(
      totalIncomeMinorUnits: 0,
      totalExpensesMinorUnits: 0,
      expenseByCategory: [],
    );

    await tester.pumpWidget(createWidgetUnderTest(stats: emptyStats));
    await tester.pumpAndSettle();

    expect(find.text('Your insights'), findsOneWidget);
    expect(find.text('CASH FLOW OVERVIEW'), findsOneWidget);
    expect(find.text('Spending breakdown'), findsOneWidget);
    expect(find.text('No expenses recorded in this period'), findsOneWidget);
  });

  testWidgets('StatisticsScreen renders cash flow and spending breakdown when data present', (tester) async {
    final populatedStats = StatisticsState(
      totalIncomeMinorUnits: 5000000, // 50,000
      totalExpensesMinorUnits: 850000, // 8,500
      expenseByCategory: [
        CategorySpending('cat-1', 'Necessary', 500000),
        CategorySpending('cat-2', 'Lifestyle', 150000),
        CategorySpending('cat-3', 'Giving', 50000),
        CategorySpending('cat-4', 'Other buckets', 150000),
      ],
    );

    final mockTrends = [
      MonthlyTrendItem(monthLabel: 'Jun', incomeMinorUnits: 4000000, expensesMinorUnits: 2000000),
      MonthlyTrendItem(monthLabel: 'Jul', incomeMinorUnits: 5500000, expensesMinorUnits: 2700000),
      MonthlyTrendItem(monthLabel: 'Aug', incomeMinorUnits: 4800000, expensesMinorUnits: 2300000),
      MonthlyTrendItem(monthLabel: 'Sep', incomeMinorUnits: 7200000, expensesMinorUnits: 3200000),
      MonthlyTrendItem(monthLabel: 'Oct', incomeMinorUnits: 6000000, expensesMinorUnits: 2500000),
      MonthlyTrendItem(monthLabel: 'Nov', incomeMinorUnits: 8500000, expensesMinorUnits: 3000000),
    ];

    await tester.pumpWidget(createWidgetUnderTest(stats: populatedStats, trends: mockTrends));
    await tester.pumpAndSettle();

    expect(find.text('Necessary'), findsWidgets);
    expect(find.text('Lifestyle'), findsOneWidget);
    expect(find.text('Giving'), findsOneWidget);
    expect(find.text('Other buckets'), findsOneWidget);
    expect(find.text('Positive'), findsOneWidget);
    expect(find.text('Largest expense category'), findsOneWidget);
  });
}
