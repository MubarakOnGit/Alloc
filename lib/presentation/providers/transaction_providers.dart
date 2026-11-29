import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/transaction_service.dart';
import '../../core/domain/transaction.dart';
import 'service_providers.dart';

enum TransactionFilter {
  all,
  income,
  expense,
  transfer
}

class TransactionFilterNotifier extends Notifier<TransactionFilter> {
  @override
  TransactionFilter build() => TransactionFilter.all;

  void setFilter(TransactionFilter filter) {
    state = filter;
  }
}

final transactionFilterProvider = NotifierProvider<TransactionFilterNotifier, TransactionFilter>(TransactionFilterNotifier.new);

final transactionHistoryProvider = StreamProvider<List<TransactionHistoryEntry>>((ref) {
  return ref.watch(transactionServiceProvider).watchTransactionHistory();
});

class TransactionSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) {
    state = query;
  }
}

final transactionSearchQueryProvider = NotifierProvider<TransactionSearchQueryNotifier, String>(TransactionSearchQueryNotifier.new);

final filteredTransactionHistoryProvider = Provider<AsyncValue<List<TransactionHistoryEntry>>>((ref) {
  final historyAsync = ref.watch(transactionHistoryProvider);
  final filter = ref.watch(transactionFilterProvider);
  final searchQuery = ref.watch(transactionSearchQueryProvider).toLowerCase().trim();
  
  return historyAsync.whenData((history) {
    var filtered = history;
    
    if (filter != TransactionFilter.all) {
      filtered = filtered.where((entry) {
        switch (filter) {
          case TransactionFilter.income:
            return entry.type.index == 0; // TransactionType.income
          case TransactionFilter.expense:
            return entry.type.index == 1; // TransactionType.expense
          case TransactionFilter.transfer:
            return entry.type.index == 2; // TransactionType.transfer
          case TransactionFilter.all:
            return true;
        }
        return false;
      }).toList();
    }
    
    if (searchQuery.isNotEmpty) {
      filtered = filtered.where((entry) {
        return (entry.title?.toLowerCase().contains(searchQuery) ?? false) ||
               (entry.sourceName?.toLowerCase().contains(searchQuery) ?? false) ||
               (entry.destinationName?.toLowerCase().contains(searchQuery) ?? false);
      }).toList();
    }
    
    return filtered;
  });
});

class MonthlyTransactionSummary {
  final int totalIncome;
  final int totalExpense;
  final int totalTransfer;

  const MonthlyTransactionSummary({
    required this.totalIncome,
    required this.totalExpense,
    required this.totalTransfer,
  });
}

final monthlyTransactionSummaryProvider = Provider<MonthlyTransactionSummary>((ref) {
  final historyAsync = ref.watch(transactionHistoryProvider);
  final history = historyAsync.value ?? [];
  final now = DateTime.now();
  final currentMonthEntries = history.where(
    (e) => e.date.year == now.year && e.date.month == now.month,
  );

  int income = 0;
  int expense = 0;
  int transfer = 0;

  for (final e in currentMonthEntries) {
    switch (e.type) {
      case TransactionType.income:
        income += e.amountMinorUnits;
        break;
      case TransactionType.expense:
        expense += e.amountMinorUnits;
        break;
      case TransactionType.transfer:
        transfer += e.amountMinorUnits;
        break;
    }
  }

  return MonthlyTransactionSummary(
    totalIncome: income,
    totalExpense: expense,
    totalTransfer: transfer,
  );
});

/// Controls whether Activity (0) or Insights (1) is active on Tab 1.
class ActivitySubTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setSubTab(int tab) => state = tab;
}

final activitySubTabProvider =
    NotifierProvider<ActivitySubTabNotifier, int>(ActivitySubTabNotifier.new);

