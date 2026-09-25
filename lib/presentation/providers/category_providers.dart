import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/repositories/category_repository.dart';
import 'database_provider.dart';
import 'repository_providers.dart';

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

class TransferableEntity {
  final String accountId;
  final String name;

  TransferableEntity({required this.accountId, required this.name});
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
      list.add(TransferableEntity(accountId: c.accountId!, name: 'Unallocated Goal Balance'));
    } else {
      list.add(TransferableEntity(accountId: c.accountId!, name: c.category.name));
    }
  }
  
  // 2. Add goals
  for (final g in goals) {
    list.add(TransferableEntity(accountId: g.accountId, name: g.name));
  }
  
  return list;
});
