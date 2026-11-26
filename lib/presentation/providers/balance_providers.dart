import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'service_providers.dart';

final totalInternalBalanceProvider = FutureProvider<int>((ref) async {
  final balanceService = ref.watch(balanceServiceProvider);
  return balanceService.getTotalInternalBalance();
});

final categoryBalanceProvider = FutureProvider.family<int, String>((ref, categoryId) async {
  final balanceService = ref.watch(balanceServiceProvider);
  return balanceService.getCategoryBalance(categoryId);
});

final accountBalanceProvider = FutureProvider.family<int, String>((ref, accountId) async {
  final balanceService = ref.watch(balanceServiceProvider);
  return balanceService.getAccountBalance(accountId);
});

final totalIncomeProvider = FutureProvider<int>((ref) async {
  final balanceService = ref.watch(balanceServiceProvider);
  return balanceService.getTotalIncome();
});

final totalExpensesProvider = FutureProvider<int>((ref) async {
  final balanceService = ref.watch(balanceServiceProvider);
  return balanceService.getTotalExpenses();
});
