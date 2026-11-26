import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/transaction_service.dart';
import 'service_providers.dart';
import 'transaction_providers.dart';
import 'category_providers.dart';
import 'database_provider.dart';

class DashboardState {
  final int totalBalance;
  final List<CategoryBalance> categoryBalances;
  final List<TransactionHistoryEntry> recentActivity;

  const DashboardState({
    required this.totalBalance,
    required this.categoryBalances,
    required this.recentActivity,
  });
}

class CategoryBalance {
  final String categoryId;
  final String categoryName;
  final int balance;
  final List<CategoryBalance> children;

  const CategoryBalance({
    required this.categoryId,
    required this.categoryName,
    required this.balance,
    this.children = const [],
  });
}

final dashboardStateProvider = FutureProvider<DashboardState>((ref) async {
  final balanceService = ref.watch(balanceServiceProvider);

  // Run concurrently with explicit typed futures
  final totalBalanceFuture = balanceService.getTotalInternalBalance();
  final categoryBalancesFuture = balanceService.getAllCategoryBalances();
  final treeFuture = ref.watch(categoryTreeProvider.future);

  // Watch live transaction stream for reactivity — slice first 5 for Recent Activity
  final historyAsync = ref.watch(transactionHistoryProvider);
  final recentActivity = historyAsync.asData?.value.take(5).toList() ?? [];

  final totalBalance = await totalBalanceFuture;
  final balancesMap = await categoryBalancesFuture;
  final tree = await treeFuture;

  CategoryBalance buildBalanceTree(CategoryTreeNode node) {
    if (node.children.isEmpty) {
      return CategoryBalance(
        categoryId: node.entity.category.id,
        categoryName: node.entity.category.name,
        balance: balancesMap[node.entity.category.id] ?? 0,
      );
    } else {
      final childBalances = node.children.map(buildBalanceTree).toList();
      final totalChildBalance = childBalances.fold(0, (sum, cb) => sum + cb.balance);
      return CategoryBalance(
        categoryId: node.entity.category.id,
        categoryName: node.entity.category.name,
        balance: totalChildBalance,
        children: childBalances,
      );
    }
  }

  final categoryBalances = tree.map(buildBalanceTree).toList();

  return DashboardState(
    totalBalance: totalBalance,
    categoryBalances: categoryBalances,
    recentActivity: recentActivity,
  );
});

// ─── Allocation Breakdown (empty-state fallback for pie chart) ────────────────

/// A single allocation slice — used when there are no transactions yet so the
/// pie chart can display the user's configured allocation percentages.
class AllocationSlice {
  final String categoryId;
  final String categoryName;
  final int basisPoints; // 0–10000

  const AllocationSlice({
    required this.categoryId,
    required this.categoryName,
    required this.basisPoints,
  });
}

/// Reads the root AllocationConfig + its Rules from the database and returns
/// a list of [AllocationSlice] for categories that have a non-zero allocation.
final allocationBreakdownProvider =
    FutureProvider<List<AllocationSlice>>((ref) async {
  final db = ref.watch(databaseProvider);

  final configs = await db.select(db.allocationConfigs).get();
  // Find the root config (no parentCategoryId)
  final rootConfig =
      configs.where((c) => c.parentCategoryId == null).firstOrNull;
  if (rootConfig == null) return [];

  final rules = await (db.select(db.allocationRules)
        ..where((r) => r.configId.equals(rootConfig.id)))
      .get();

  // Fetch category names
  final allCategories = await db.select(db.categories).get();
  final nameMap = {for (final c in allCategories) c.id: c.name};

  return rules
      .where((r) => r.percentageBasisPoints > 0)
      .map((r) => AllocationSlice(
            categoryId: r.categoryId,
            categoryName: nameMap[r.categoryId] ?? r.categoryId,
            basisPoints: r.percentageBasisPoints,
          ))
      .toList();
});

/// Map of categoryId -> spent amount in minor units this month.
final categorySpendingMapProvider = FutureProvider<Map<String, int>>((ref) async {
  final balanceService = ref.watch(balanceServiceProvider);
  final now = DateTime.now();
  final startOfMonth = DateTime(now.year, now.month, 1);
  final spendings = await balanceService.getExpenseByCategory(start: startOfMonth);
  return {for (final s in spendings) s.categoryId: s.totalAmountMinorUnits};
});
