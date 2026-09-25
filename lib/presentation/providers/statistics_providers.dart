import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'service_providers.dart';
import '../../core/services/balance_service.dart';

enum TimeRange {
  thisWeek,
  thisMonth,
  lastMonth,
  thisYear,
  allTime,
}

class StatisticsState {
  final int totalIncomeMinorUnits;
  final int totalExpensesMinorUnits;
  final List<CategorySpending> expenseByCategory;

  StatisticsState({
    required this.totalIncomeMinorUnits,
    required this.totalExpensesMinorUnits,
    required this.expenseByCategory,
  });
}

class TimeRangeNotifier extends Notifier<TimeRange> {
  @override
  TimeRange build() => TimeRange.thisMonth;
  
  void setRange(TimeRange range) {
    state = range;
  }
}

final timeRangeProvider = NotifierProvider<TimeRangeNotifier, TimeRange>(TimeRangeNotifier.new);

final statisticsProvider = FutureProvider<StatisticsState>((ref) async {
  final range = ref.watch(timeRangeProvider);
  final balanceService = ref.watch(balanceServiceProvider);

  DateTime? start;
  DateTime? end;

  final now = DateTime.now();
  
  switch (range) {
    case TimeRange.thisWeek:
      // Monday = 1, Sunday = 7
      final diff = now.weekday - 1;
      start = DateTime(now.year, now.month, now.day).subtract(Duration(days: diff));
      end = start.add(const Duration(days: 7));
      break;
    case TimeRange.thisMonth:
      start = DateTime(now.year, now.month, 1);
      end = DateTime(now.year, now.month + 1, 1); // Handles December nicely in Dart
      break;
    case TimeRange.lastMonth:
      start = DateTime(now.year, now.month - 1, 1);
      end = DateTime(now.year, now.month, 1);
      break;
    case TimeRange.thisYear:
      start = DateTime(now.year, 1, 1);
      end = DateTime(now.year + 1, 1, 1);
      break;
    case TimeRange.allTime:
      start = null;
      end = null;
      break;
  }

  final income = await balanceService.getTotalIncome(start: start, end: end);
  final expenses = await balanceService.getTotalExpenses(start: start, end: end);
  final byCategory = await balanceService.getExpenseByCategory(start: start, end: end);

  // Sort by highest amount spent
  byCategory.sort((a, b) => b.totalAmountMinorUnits.compareTo(a.totalAmountMinorUnits));

  return StatisticsState(
    totalIncomeMinorUnits: income,
    totalExpensesMinorUnits: expenses,
    expenseByCategory: byCategory,
  );
});
