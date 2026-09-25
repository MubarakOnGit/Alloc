import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database/database.dart';
import '../database/tables/accounts.dart';
import '../database/repositories/category_repository.dart';
import '../database/repositories/app_settings_repository.dart';
import '../domain/errors.dart';
import 'balance_service.dart';

class ConfigurationService {
  final AppDatabase db;
  final CategoryRepository categoryRepo;
  final AppSettingsRepository settingsRepo;
  final BalanceService balanceService;
  final Uuid _uuid = const Uuid();

  ConfigurationService({
    required this.db,
    required this.categoryRepo,
    required this.settingsRepo,
    required this.balanceService,
  });

  /// 1. Add Category
  Future<void> addCategory(String name, {String? parentId}) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('Category name cannot be empty');
    }

    await db.transaction(() async {
      final now = DateTime.now();

      // If parentId provided, validate parent and do atomic conversion
      if (parentId != null) {
        final parent = await (db.select(db.categories)..where((c) => c.id.equals(parentId))).getSingleOrNull();
        if (parent == null) throw ArgumentError('Parent category not found');
        
        if (parent.accountId != null) {
          // Leaf -> Container conversion
          final balance = await balanceService.getCategoryBalance(parentId);
          if (balance > 0) {
            throw InvalidCategoryException('Cannot add subcategories to a category that currently holds a balance. Please transfer the funds out first.');
          }
          // Mark as container: nullify accountId (history remains in accounts table)
          await (db.update(db.categories)..where((c) => c.id.equals(parentId))).write(
            CategoriesCompanion(accountId: const Value(null), updatedAt: Value(now)),
          );
        }
      }

      final childAccountId = _uuid.v4();
      final childCategoryId = _uuid.v4();

      // Create internal account for child
      await db.into(db.accounts).insert(
        AccountsCompanion.insert(
          id: childAccountId,
          type: AccountType.internal,
          name: 'Category Account ($name)',
          createdAt: now,
          updatedAt: now,
        ),
      );

      // Create child category
      await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          id: childCategoryId,
          accountId: Value(childAccountId),
          parentId: Value(parentId),
          name: name.trim(),
          createdAt: now,
          updatedAt: now,
        ),
      );

      // Manage config
      var query = db.select(db.allocationConfigs);
      if (parentId == null) {
        query.where((c) => c.parentCategoryId.isNull());
      } else {
        query.where((c) => c.parentCategoryId.equals(parentId));
      }
      final configs = await query.get();
      
      String configId;
      int newPercentage = 0;
      int maxSort = 0;

      if (configs.isEmpty) {
        // Create config for this parent
        configId = _uuid.v4();
        await db.into(db.allocationConfigs).insert(AllocationConfigsCompanion.insert(
          id: configId,
          parentCategoryId: Value(parentId),
          name: parentId == null ? 'Root Allocation' : 'Config for $parentId',
          createdAt: now,
          updatedAt: now,
        ));
        // First child gets 100%
        newPercentage = 10000;
      } else {
        configId = configs.first.id;
        final existingRules = await (db.select(db.allocationRules)
          ..where((r) => r.configId.equals(configId))).get();
        maxSort = existingRules.fold(0, (max, r) => r.sortOrder > max ? r.sortOrder : max);
        newPercentage = 0; // Requires manual update by user to balance
      }
      
      // Add rule
      await db.into(db.allocationRules).insert(
        AllocationRulesCompanion.insert(
          id: _uuid.v4(),
          configId: configId,
          categoryId: childCategoryId,
          percentageBasisPoints: newPercentage,
          sortOrder: maxSort + 1,
          createdAt: now,
          updatedAt: now,
        ),
      );
    });
  }

  /// 2. Rename Category
  Future<void> renameCategory(String id, String newName) async {
    if (newName.trim().isEmpty) {
      throw ArgumentError('Category name cannot be empty');
    }

    await db.transaction(() async {
      final cat = await (db.select(db.categories)..where((c) => c.id.equals(id))).getSingleOrNull();
      if (cat == null) throw ArgumentError('Category not found');

      await (db.update(db.categories)..where((c) => c.id.equals(id))).write(
        CategoriesCompanion(name: Value(newName.trim()), updatedAt: Value(DateTime.now())),
      );

      if (cat.accountId != null) {
        await (db.update(db.accounts)..where((a) => a.id.equals(cat.accountId!))).write(
          AccountsCompanion(name: Value('Category Account (${newName.trim()})'), updatedAt: Value(DateTime.now())),
        );
      }
    });
  }

  /// 3. Update Allocations for a specific config
  Future<void> updateAllocations(String configId, Map<String, int> allocationsBps) async {
    final total = allocationsBps.values.fold(0, (sum, bp) => sum + bp);
    if (total != 10000) {
      throw ArgumentError('Total allocation must equal exactly 100% (10000 basis points)');
    }

    await db.transaction(() async {
      final config = await (db.select(db.allocationConfigs)..where((c) => c.id.equals(configId))).getSingleOrNull();
      if (config == null) throw StateError('Allocation configuration not found');
      
      final existingRules = await (db.select(db.allocationRules)
        ..where((r) => r.configId.equals(configId))).get();

      for (final rule in existingRules) {
        final newBp = allocationsBps[rule.categoryId];
        if (newBp != null && newBp != rule.percentageBasisPoints) {
          if (newBp < 0 || newBp > 10000) throw ArgumentError('Invalid percentage basis points');
          
          await (db.update(db.allocationRules)..where((r) => r.id.equals(rule.id))).write(
            AllocationRulesCompanion(
              percentageBasisPoints: Value(newBp),
              updatedAt: Value(DateTime.now()),
            ),
          );
        }
      }
    });
  }

  /// 5. Delete Category
  Future<void> deleteCategory(String categoryId) async {
    final goalsId = await settingsRepo.getGoalsCategoryId();
    if (categoryId == goalsId) {
      throw InvalidCategoryException('The Goals category is a core system requirement and cannot be deleted.');
    }

    await db.transaction(() async {
      final cat = await (db.select(db.categories)..where((c) => c.id.equals(categoryId))).getSingleOrNull();
      if (cat == null) throw ArgumentError('Category not found');
      
      if (cat.accountId != null) {
        final count = await (db.select(db.ledgerEntries)
          ..where((l) => l.accountId.equals(cat.accountId!))).get();
        if (count.isNotEmpty) {
          throw ArgumentError('Cannot permanently delete a category with ledger history. If you no longer want to use it, set its allocation to 0%.');
        }
      }

      // Ensure no children have ledger entries
      final children = await (db.select(db.categories)..where((c) => c.parentId.equals(categoryId))).get();
      for (final child in children) {
         if (child.accountId != null) {
            final childCount = await (db.select(db.ledgerEntries)
              ..where((l) => l.accountId.equals(child.accountId!))).get();
            if (childCount.isNotEmpty) {
              throw ArgumentError('Cannot delete a category whose subcategories have ledger history.');
            }
         }
      }

      // Delete child rules and child categories
      final childConfigs = await (db.select(db.allocationConfigs)..where((c) => c.parentCategoryId.equals(categoryId))).get();
      if (childConfigs.isNotEmpty) {
         await (db.delete(db.allocationRules)..where((r) => r.configId.equals(childConfigs.first.id))).go();
         await (db.delete(db.allocationConfigs)..where((c) => c.id.equals(childConfigs.first.id))).go();
      }
      for (final child in children) {
         await (db.delete(db.categories)..where((c) => c.id.equals(child.id))).go();
         if (child.accountId != null) {
            await (db.delete(db.accounts)..where((a) => a.id.equals(child.accountId!))).go();
         }
      }

      // Delete this category's rule in its parent's config
      var query = db.select(db.allocationConfigs);
      if (cat.parentId == null) {
        query.where((c) => c.parentCategoryId.isNull());
      } else {
        query.where((c) => c.parentCategoryId.equals(cat.parentId!));
      }
      final parentConfigs = await query.get();
      if (parentConfigs.isNotEmpty) {
        await (db.delete(db.allocationRules)
          ..where((r) => r.configId.equals(parentConfigs.first.id) & r.categoryId.equals(categoryId))).go();
      }
      
      await (db.delete(db.categories)..where((c) => c.id.equals(categoryId))).go();
      if (cat.accountId != null) {
        await (db.delete(db.accounts)..where((a) => a.id.equals(cat.accountId!))).go();
      }
    });
  }

  /// 6. Update Currency
  Future<void> updateCurrency(String currencyCode) async {
    await settingsRepo.setPrimaryCurrency(currencyCode);
  }
}
