import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/repositories/category_repository.dart';
import 'database_provider.dart';
import 'onboarding_providers.dart';
import 'repository_providers.dart';

final categoryIconsMapProvider = FutureProvider<Map<String, String>>((ref) async {
  final repo = ref.watch(appSettingsRepositoryProvider);
  return repo.getAllCategoryIcons();
});

final spendableCategoriesProvider = FutureProvider<List<CategoryEntityWithAccount>>((ref) async {
  final repo = ref.watch(categoryRepositoryProvider);
  final allWithAccounts = await repo.getAllCategoriesWithAccounts();
  return allWithAccounts.where((c) => c.isSpendable).toList();
});

class CategoryTreeNode {
  final CategoryEntityWithAccount entity;
  final List<CategoryTreeNode> children;

  CategoryTreeNode({required this.entity, required this.children});
}

final categoryTreeProvider = FutureProvider<List<CategoryTreeNode>>((ref) async {
  final repo = ref.watch(categoryRepositoryProvider);
  final allWithAccounts = await repo.getAllCategoriesWithAccounts();
  
  CategoryTreeNode buildTree(CategoryEntityWithAccount parent) {
    final children = allWithAccounts
        .where((c) => c.category.parentId == parent.category.id)
        .map(buildTree)
        .toList();
    return CategoryTreeNode(entity: parent, children: children);
  }

  // Roots have no parentId
  final roots = allWithAccounts
      .where((c) => c.category.parentId == null)
      .map(buildTree)
      .toList();
      
  return roots;
});

/// Watches the dynamic CategoryTreeNode for a specific bucket ID.
/// Automatically updates whenever [categoryTreeProvider] emits new tree state.
final bucketNodeProvider = Provider.family<CategoryTreeNode?, String>((ref, bucketId) {
  final tree = ref.watch(categoryTreeProvider).value ?? [];
  CategoryTreeNode? findNode(List<CategoryTreeNode> nodes) {
    for (final node in nodes) {
      if (node.entity.category.id == bucketId) return node;
      final child = findNode(node.children);
      if (child != null) return child;
    }
    return null;
  }
  return findNode(tree);
});

/// Fetches the allocation rules for a specific parent bucket category ID (null for root).
/// Returns Map of categoryId -> basisPoints (e.g., 5000 = 50%).
final categoryAllocationsProvider = FutureProvider.family<Map<String, int>, String?>((ref, parentCategoryId) async {
  final db = ref.watch(databaseProvider);
  
  var query = db.select(db.allocationConfigs);
  if (parentCategoryId == null) {
    query.where((c) => c.parentCategoryId.isNull());
  } else {
    query.where((c) => c.parentCategoryId.equals(parentCategoryId));
  }
  final configs = await query.get();
  if (configs.isEmpty) return {};

  final configId = configs.first.id;
  final rules = await (db.select(db.allocationRules)
    ..where((r) => r.configId.equals(configId))).get();

  final map = <String, int>{};
  for (final r in rules) {
    map[r.categoryId] = r.percentageBasisPoints;
  }
  return map;
});

class TransferableEntity {
  final String accountId;
  final String name;
  final String? categoryId;

  TransferableEntity({
    required this.accountId,
    required this.name,
    this.categoryId,
  });
}

final transferableAccountsProvider = FutureProvider<List<TransferableEntity>>((ref) async {
  final categories = await ref.watch(spendableCategoriesProvider.future);
  
  // We need to fetch goals from the database directly, or via goalService
  // Since we don't have a direct future provider for goals, we can read them from db.
  // Actually, we can just use the goalRepository or db directly.
  final db = ref.watch(databaseProvider);
  final goals = await db.select(db.goals).get();
  
  final list = <TransferableEntity>[];
  
  // 1. Add categories
  for (final c in categories) {
    if (c.category.name == 'Goals') {
      list.add(TransferableEntity(
        accountId: c.accountId!,
        name: 'Unallocated Goal Balance',
        categoryId: c.category.id,
      ));
    } else {
      list.add(TransferableEntity(
        accountId: c.accountId!,
        name: c.category.name,
        categoryId: c.category.id,
      ));
    }
  }
  
  // 2. Add goals
  for (final g in goals) {
    list.add(TransferableEntity(accountId: g.accountId, name: g.name));
  }
  
  return list;
});
