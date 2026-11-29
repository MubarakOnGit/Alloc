import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database/database.dart';
import '../database/repositories/app_settings_repository.dart';
import '../database/repositories/category_repository.dart';
import '../database/repositories/account_repository.dart';
import '../database/tables/accounts.dart';
import '../domain/category.dart';
import '../domain/errors.dart';

/// Data class representing one user-configured allocation entry during onboarding.
class OnboardingAllocationEntry {
  final String categoryId;
  final int basisPoints;
  final int sortOrder;

  const OnboardingAllocationEntry({
    required this.categoryId,
    required this.basisPoints,
    required this.sortOrder,
  });
}

/// Service that orchestrates the initial financial system bootstrap.
///
/// The UI is NOT allowed to:
///   • access Drift directly
///   • construct database rows
///   • call AllocationEngine
///   • calculate basis points
///
/// All persistence is delegated through this service.
class OnboardingService {
  final AppDatabase db;
  final AppSettingsRepository settingsRepo;
  final CategoryRepository categoryRepo;
  final AccountRepository accountRepo;
  final Uuid _uuid;

  OnboardingService({
    required this.db,
    required this.settingsRepo,
    required this.categoryRepo,
    required this.accountRepo,
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  /// Resets the database to a fresh state with default categories and allocation rules seeded.
  Future<void> resetToDefaults({String primaryCurrency = 'INR'}) async {
    await db.wipeAllData();
    await saveCurrency(primaryCurrency);
    await bootstrapDefaultCategories();

    final categories = await categoryRepo.getAllCategoriesWithAccounts();
    final spendable = categories.where((c) => c.isSpendable).toList();

    // Default allocation distribution:
    // Necessary 40%, Savings 40%, Backup 10%, Give 5%, Entertainment 5%, Goals 0%
    final defaultPercentages = [4000, 4000, 1000, 500, 500, 0];
    final entries = <OnboardingAllocationEntry>[];

    for (int i = 0; i < spendable.length; i++) {
      entries.add(OnboardingAllocationEntry(
        categoryId: spendable[i].category.id,
        basisPoints: i < defaultPercentages.length ? defaultPercentages[i] : 0,
        sortOrder: i,
      ));
    }

    // Ensure sum equals 10000 basis points
    final currentTotal = entries.fold(0, (sum, e) => sum + e.basisPoints);
    if (currentTotal != 10000 && entries.isNotEmpty) {
      final diff = 10000 - currentTotal;
      entries[0] = OnboardingAllocationEntry(
        categoryId: entries[0].categoryId,
        basisPoints: entries[0].basisPoints + diff,
        sortOrder: entries[0].sortOrder,
      );
    }

    if (entries.isNotEmpty) {
      await saveAllocationConfig(entries);
    }
  }

  // ─── Queries ─────────────────────────────────────────────────────────────

  Future<bool> isOnboardingComplete() => settingsRepo.isOnboardingComplete();

  Future<String> getPrimaryCurrency() => settingsRepo.getPrimaryCurrency();

  // ─── Step 2: Currency ────────────────────────────────────────────────────

  Future<void> saveCurrency(String currencyCode) async {
    await settingsRepo.setPrimaryCurrency(currencyCode);
  }

  // ─── Step 3: Categories ──────────────────────────────────────────────────

  /// Default categories for a fresh user. Each is a spendable leaf (no parent).
  static List<OnboardingDefaultCategory> get defaultCategories => [
        const OnboardingDefaultCategory(name: 'Necessary', emoji: '🏠'),
        const OnboardingDefaultCategory(name: 'Savings', emoji: '💰'),
        const OnboardingDefaultCategory(name: 'Backup', emoji: '🛡️'),
        const OnboardingDefaultCategory(name: 'Give', emoji: '🤝'),
        const OnboardingDefaultCategory(name: 'Entertainment', emoji: '🎉'),
        const OnboardingDefaultCategory(name: 'Goals', emoji: '🎯'),
      ];

  /// Bootstraps default categories/accounts if they don't already exist.
  /// Idempotent: safe to call multiple times. Returns existing data on repeats.
  Future<void> bootstrapDefaultCategories() async {
    final existing = await categoryRepo.getAllCategoriesWithAccounts();
    // Only bootstrap if NO categories exist yet.
    if (existing.isNotEmpty) return;

    await db.transaction(() async {
      for (final def in defaultCategories) {
        final catId = _uuid.v4();
        final accId = _uuid.v4();
        final now = DateTime.now();

        // Create the backing internal account first
        await db.into(db.accounts).insert(AccountsCompanion.insert(
          id: accId,
          type: AccountType.internal,
          name: '${def.name} Account',
          createdAt: now,
          updatedAt: now,
        ));

        // Create the spendable leaf category pointing to the account
        await db.into(db.categories).insert(CategoriesCompanion.insert(
          id: catId,
          name: def.name,
          accountId: Value(accId),
          parentId: const Value(null),
          createdAt: now,
          updatedAt: now,
        ));

        if (def.name == 'Goals') {
          await settingsRepo.setGoalsCategoryId(catId);
        }
      }
    });

    // 2. Ensure "General Income" external account exists
    final extAccounts = await accountRepo.getExternalAccounts();
    if (extAccounts.isEmpty) {
      final now = DateTime.now();
      await accountRepo.createAccount(
        AccountEntity(
          id: const Uuid().v4(),
          type: AccountType.external,
          name: 'General Income',
          createdAt: now,
          updatedAt: now,
        ),
      );

      // 4. Create default 'General Expense' external sink account
      await accountRepo.createAccount(
        AccountEntity(
          id: const Uuid().v4(),
          type: AccountType.external,
          name: 'General Expense',
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
  }

  /// Creates a new spendable leaf category during onboarding (or post-onboarding).
  Future<CategoryWithAccount> createCategory(String name, {String? parentId}) async {
    name = name.trim();
    if (name.isEmpty) throw InvalidCategoryException('Category name must not be blank');

    final existing = await categoryRepo.getAllCategoriesWithAccounts();

    // Prevent duplicate siblings
    final siblings = existing.where((c) => c.category.parentId == parentId).toList();
    if (siblings.any((c) => c.category.name.toLowerCase() == name.toLowerCase())) {
      throw InvalidCategoryException('A category named "$name" already exists');
    }

    final catId = _uuid.v4();
    final accId = _uuid.v4();
    final now = DateTime.now();

    await db.transaction(() async {
      await db.into(db.accounts).insert(AccountsCompanion.insert(
        id: accId,
        type: AccountType.internal,
        name: '$name Account',
        createdAt: now,
        updatedAt: now,
      ));
      await db.into(db.categories).insert(CategoriesCompanion.insert(
        id: catId,
        name: name,
        accountId: Value(accId),
        parentId: Value(parentId),
        createdAt: now,
        updatedAt: now,
      ));
    });

    return CategoryWithAccount(
      category: Category(id: catId, name: name, parentId: parentId),
      accountId: accId,
    );
  }

  /// Renames an existing category.
  Future<void> renameCategory(String categoryId, String newName) async {
    newName = newName.trim();
    if (newName.isEmpty) throw InvalidCategoryException('Category name must not be blank');
    await (db.update(db.categories)..where((c) => c.id.equals(categoryId))).write(
      CategoriesCompanion(name: Value(newName), updatedAt: Value(DateTime.now())),
    );
  }

  /// Deletes a category IF it has no financial history.
  /// Never deletes a category that has ledger entries.
  Future<void> deleteCategory(String categoryId) async {
    final hasLedger = await _categoryHasLedgerHistory(categoryId);
    if (hasLedger) {
      throw InvalidCategoryException(
          'Cannot delete a category with transaction history. Archive it instead.');
    }

    // Also block if any child has history
    final children = await (db.select(db.categories)
          ..where((c) => c.parentId.equals(categoryId)))
        .get();
    for (final child in children) {
      if (await _categoryHasLedgerHistory(child.id)) {
        throw InvalidCategoryException(
            'Cannot delete a category whose sub-categories have transaction history.');
      }
    }

    await db.transaction(() async {
      // Delete children first
      for (final child in children) {
        final childRow = await (db.select(db.categories)
              ..where((c) => c.id.equals(child.id)))
            .getSingleOrNull();
        if (childRow?.accountId != null) {
          await (db.delete(db.accounts)
                ..where((a) => a.id.equals(childRow!.accountId!)))
              .go();
        }
        await (db.delete(db.categories)..where((c) => c.id.equals(child.id))).go();
      }
      // Delete parent
      final catRow = await (db.select(db.categories)
            ..where((c) => c.id.equals(categoryId)))
          .getSingleOrNull();
      if (catRow?.accountId != null) {
        await (db.delete(db.accounts)
              ..where((a) => a.id.equals(catRow!.accountId!)))
            .go();
      }
      await (db.delete(db.categories)..where((c) => c.id.equals(categoryId))).go();
    });
  }

  Future<bool> _categoryHasLedgerHistory(String categoryId) async {
    final cat = await (db.select(db.categories)
          ..where((c) => c.id.equals(categoryId)))
        .getSingleOrNull();
    if (cat == null || cat.accountId == null) return false;

    final count = await (db.select(db.ledgerEntries)
          ..where((l) => l.accountId.equals(cat.accountId!)))
        .get();
    return count.isNotEmpty;
  }

  // ─── Step 4: Allocation Config ───────────────────────────────────────────

  /// Saves the root allocation configuration atomically.
  ///
  /// Validates:
  ///   • at least one rule
  ///   • each basisPoints in 0..10000
  ///   • no duplicate categoryId
  ///   • every category exists and is a spendable leaf
  ///   • sum == exactly 10000
  Future<void> saveAllocationConfig(List<OnboardingAllocationEntry> entries) async {
    if (entries.isEmpty) {
      throw InvalidAllocationException('At least one allocation rule is required');
    }

    final categoryIds = entries.map((e) => e.categoryId).toList();
    if (categoryIds.toSet().length != categoryIds.length) {
      throw InvalidAllocationException('Duplicate category in allocation rules');
    }

    for (final entry in entries) {
      if (entry.basisPoints < 0 || entry.basisPoints > 10000) {
        throw InvalidAllocationException(
            'Each allocation must be between 0 and 10000 basis points');
      }
      // Validate category is a spendable leaf
      final cat = await (db.select(db.categories)
            ..where((c) => c.id.equals(entry.categoryId)))
          .getSingleOrNull();
      if (cat == null) {
        throw InvalidAllocationException('Category ${entry.categoryId} does not exist');
      }
      if (cat.accountId == null) {
        throw InvalidAllocationException(
            '"${cat.name}" is a container category and cannot be an allocation destination');
      }
    }

    final total = entries.fold(0, (sum, e) => sum + e.basisPoints);
    if (total != 10000) {
      throw InvalidAllocationException(
          'Allocation must total exactly 10000 basis points (100%). Got $total');
    }

    final now = DateTime.now();

    await db.transaction(() async {
      // Remove any existing root config + rules atomically
      final existingConfigs = await (db.select(db.allocationConfigs)
            ..where((c) => c.parentCategoryId.isNull()))
          .get();
      for (final cfg in existingConfigs) {
        await (db.delete(db.allocationRules)..where((r) => r.configId.equals(cfg.id))).go();
        await (db.delete(db.allocationConfigs)..where((c) => c.id.equals(cfg.id))).go();
      }

      // Create fresh config
      final configId = _uuid.v4();
      await db.into(db.allocationConfigs).insert(AllocationConfigsCompanion.insert(
        id: configId,
        name: 'Default Allocation',
        createdAt: now,
        updatedAt: now,
      ));

      // Insert rules
      for (final entry in entries) {
        await db.into(db.allocationRules).insert(AllocationRulesCompanion.insert(
          id: _uuid.v4(),
          configId: configId,
          categoryId: entry.categoryId,
          percentageBasisPoints: entry.basisPoints,
          sortOrder: entry.sortOrder,
          createdAt: now,
          updatedAt: now,
        ));
      }
    });
  }

  // ─── Step 5: Complete Onboarding ─────────────────────────────────────────

  /// Validates the full configuration, then marks onboarding complete atomically.
  Future<void> completeOnboarding() async {
    // Verify a valid root allocation config exists
    final configs = await (db.select(db.allocationConfigs)
          ..where((c) => c.parentCategoryId.isNull()))
        .get();
    if (configs.isEmpty) {
      throw InvalidAllocationException(
          'Cannot complete onboarding: no allocation configuration found');
    }

    final rules = await (db.select(db.allocationRules)
          ..where((r) => r.configId.equals(configs.first.id)))
        .get();
    if (rules.isEmpty) {
      throw InvalidAllocationException(
          'Cannot complete onboarding: allocation configuration has no rules');
    }

    final total = rules.fold(0, (sum, r) => sum + r.percentageBasisPoints);
    if (total != 10000) {
      throw InvalidAllocationException(
          'Cannot complete onboarding: allocation totals $total basis points (must be 10000)');
    }

    // All valid — mark complete
    await settingsRepo.setOnboardingComplete(true);
  }
}

// ─── Supporting types ─────────────────────────────────────────────────────

class OnboardingDefaultCategory {
  final String name;
  final String emoji;
  const OnboardingDefaultCategory({required this.name, required this.emoji});
}

class CategoryWithAccount {
  final Category category;
  final String accountId;

  const CategoryWithAccount({required this.category, required this.accountId});
}
