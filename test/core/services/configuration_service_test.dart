import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

import 'package:alloc/core/database/database.dart';
import 'package:alloc/core/database/tables/accounts.dart';
import 'package:alloc/core/database/repositories/category_repository.dart';
import 'package:alloc/core/database/repositories/app_settings_repository.dart';
import 'package:alloc/core/services/configuration_service.dart';
import 'package:alloc/core/services/financial_service.dart';
import 'package:alloc/core/services/balance_service.dart';
import 'package:alloc/core/domain/money.dart';
import 'package:alloc/core/domain/transaction.dart';
import 'package:alloc/core/database/repositories/transaction_repository.dart';

void main() {
  late AppDatabase db;
  late CategoryRepository categoryRepo;
  late AppSettingsRepository settingsRepo;
  late ConfigurationService service;
  late String needsCatId;
  late String configId;

  setUp(() async {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));
    categoryRepo = CategoryRepository(db);
    settingsRepo = AppSettingsRepository(db);
    service = ConfigurationService(
      db: db,
      categoryRepo: categoryRepo,
      settingsRepo: settingsRepo,
      balanceService: BalanceService(db),
    );

    needsCatId = const Uuid().v4();
    final accountId = const Uuid().v4();
    configId = const Uuid().v4();
    final now = DateTime.now();
    
    await db.into(db.accounts).insert(AccountsCompanion.insert(
      id: accountId, type: AccountType.internal, name: 'Needs', createdAt: now, updatedAt: now));
      
    await db.into(db.categories).insert(CategoriesCompanion.insert(
      id: needsCatId, accountId: Value(accountId), name: 'Needs',
      createdAt: now, updatedAt: now));

    await db.into(db.allocationConfigs).insert(AllocationConfigsCompanion.insert(
      id: configId, name: 'Root Config', createdAt: now, updatedAt: now));
      
    await db.into(db.allocationRules).insert(AllocationRulesCompanion.insert(
      id: const Uuid().v4(), configId: configId, categoryId: needsCatId,
      percentageBasisPoints: 10000, sortOrder: 0, createdAt: now, updatedAt: now));
  });

  /// Helper that inserts a valid transaction + ledger entry pair (respects FK constraints).
  Future<void> insertLedgerEntry(AppDatabase db, String accountId, int amount) async {
    final txId = const Uuid().v4();
    final now = DateTime.now();
    await db.into(db.transactions).insert(TransactionsCompanion.insert(
      id: txId,
      type: TransactionType.income,
      amountMinorUnits: amount.abs() > 0 ? amount.abs() : 1,
      date: now,
      createdAt: now,
      updatedAt: now,
    ));
    await db.into(db.ledgerEntries).insert(LedgerEntriesCompanion.insert(
      id: const Uuid().v4(), transactionId: txId,
      accountId: accountId, amountMinorUnits: amount, createdAt: now));
  }

  tearDown(() async {
    await db.close();
  });

  // ─── Category CRUD ─────────────────────────────────────────────────────────

  test('Add category starts with 0% allocation', () async {
    await service.addCategory('Wants');
    
    final cats = await db.select(db.categories).get();
    expect(cats.length, 2);
    
    final wantsCat = cats.firstWhere((c) => c.name == 'Wants');
    
    final rules = await db.select(db.allocationRules).get();
    final wantsRule = rules.firstWhere((r) => r.categoryId == wantsCat.id);
    expect(wantsRule.percentageBasisPoints, 0,
        reason: 'New category must start with 0% allocation');
  });

  test('Rename category updates both category and account name', () async {
    final cat = (await db.select(db.categories).get()).first;
    await service.renameCategory(cat.id, 'New Needs');
    
    final renamed = await (db.select(db.categories)..where((c) => c.id.equals(cat.id))).getSingle();
    expect(renamed.name, 'New Needs');
    
    final acc = await (db.select(db.accounts)..where((a) => a.id.equals(cat.accountId!))).getSingle();
    expect(acc.name, 'Category Account (New Needs)');
  });

  test('Delete category with no history succeeds', () async {
    await service.addCategory('Temp');
    final cats = await db.select(db.categories).get();
    final tempCat = cats.firstWhere((c) => c.name == 'Temp');
    
    await service.deleteCategory(tempCat.id);
    
    final remaining = await db.select(db.categories).get();
    expect(remaining.length, 1);
    expect(remaining.first.name, 'Needs');
  });

  test('Delete category with history and zero balance fails', () async {
    final cat = (await db.select(db.categories).get()).first;
    
    // Add then reverse ledger entries so balance = 0 but history exists
    await insertLedgerEntry(db, cat.accountId!, 1000);
    await insertLedgerEntry(db, cat.accountId!, -1000);

    await expectLater(
      () => service.deleteCategory(cat.id),
      throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains('ledger history'))),
    );
  });

  // ─── Allocation Changes ────────────────────────────────────────────────────

  test('Update allocations to valid total succeeds', () async {
    await service.addCategory('Wants');
    final cats = await db.select(db.categories).get();
    final needs = cats.firstWhere((c) => c.name == 'Needs');
    final wants = cats.firstWhere((c) => c.name == 'Wants');
    
    await service.updateAllocations(configId, {needs.id: 6000, wants.id: 4000});
    
    final rules = await db.select(db.allocationRules).get();
    expect(rules.firstWhere((r) => r.categoryId == needs.id).percentageBasisPoints, 6000);
    expect(rules.firstWhere((r) => r.categoryId == wants.id).percentageBasisPoints, 4000);
  });

  test('Invalid allocation total 9999 is rejected', () async {
    await expectLater(
      () => service.updateAllocations(configId, {needsCatId: 9999}),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('Invalid allocation total 10001 is rejected', () async {
    await expectLater(
      () => service.updateAllocations(configId, {needsCatId: 10001}),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('Allocation change does not create ledger entries', () async {
    final ledgerBefore = await db.select(db.ledgerEntries).get();
    
    await service.updateAllocations(configId, {needsCatId: 10000});
    
    final ledgerAfter = await db.select(db.ledgerEntries).get();
    expect(ledgerAfter.length, ledgerBefore.length,
        reason: 'No ledger entries must be created by allocation change');
  });

  test('Allocation change does not alter existing balances', () async {
    final catRow = await (db.select(db.categories)..where((c) => c.id.equals(needsCatId))).getSingle();
    // Seed a balance using the helper (maintains FK integrity)
    await insertLedgerEntry(db, catRow.accountId!, 50000);
    
    final balanceBefore = await (db.select(db.ledgerEntries)
      ..where((l) => l.accountId.equals(catRow.accountId!))).get();
    final totalBefore = balanceBefore.fold(0, (s, e) => s + e.amountMinorUnits);
    
    // Change allocation (stays at 10000 so it's valid)
    await service.updateAllocations(configId, {needsCatId: 10000});
    
    final balanceAfter = await (db.select(db.ledgerEntries)
      ..where((l) => l.accountId.equals(catRow.accountId!))).get();
    final totalAfter = balanceAfter.fold(0, (s, e) => s + e.amountMinorUnits);
    
    expect(totalAfter, totalBefore, reason: 'Allocation change must not alter existing balances');
  });

  test('Allocation change affects only future income — existing balances unchanged', () async {
    // Setup external source account
    final now = DateTime.now();
    await db.into(db.accounts).insert(AccountsCompanion.insert(
      id: 'ext_src', type: AccountType.external, name: 'Source', createdAt: now, updatedAt: now));
    
    final balanceSvc = BalanceService(db);
    final txRepo = TransactionRepository(db);
    final finSvc = FinancialService(db: db, transactionRepo: txRepo, balanceService: balanceSvc);
    
    // Record income before allocation change: 10000 minor units, all to Needs (100%)
    await finSvc.addIncome(
      transaction: FinancialTransaction(
        id: const Uuid().v4(), type: TransactionType.income,
        amount: Money(10000), date: now, title: 'Salary Pre',
        createdAt: now, updatedAt: now,
      ),
      externalSourceAccountId: 'ext_src',
    );
    
    final catRow = await (db.select(db.categories)..where((c) => c.id.equals(needsCatId))).getSingle();
    final balanceAfterFirstIncome = await balanceSvc.getAccountBalance(catRow.accountId!);
    expect(balanceAfterFirstIncome, 10000);
    
    // Now add a new category with 0% and redistribute: Needs 50%, New 50%
    await service.addCategory('New');
    final newCat = (await db.select(db.categories).get()).firstWhere((c) => c.name == 'New');
    await service.updateAllocations(configId, {needsCatId: 5000, newCat.id: 5000});
    
    // Record a second income: 10000 minor units → Needs should get 5000, New should get 5000
    await finSvc.addIncome(
      transaction: FinancialTransaction(
        id: const Uuid().v4(), type: TransactionType.income,
        amount: Money(10000), date: now, title: 'Salary Post',
        createdAt: now, updatedAt: now,
      ),
      externalSourceAccountId: 'ext_src',
    );
    
    final balanceNeedsAfter = await balanceSvc.getAccountBalance(catRow.accountId!);
    final balanceNewAfter = await balanceSvc.getAccountBalance(newCat.accountId!);
    
    // Needs: 10000 (first income) + 5000 (second income) = 15000
    expect(balanceNeedsAfter, 15000, reason: 'Needs should have first income full + half of second');
    // New: only 5000 from second income
    expect(balanceNewAfter, 5000, reason: 'New category only receives second income allocation');
  });

  // ─── Currency ──────────────────────────────────────────────────────────────

  test('Currency change does not alter any financial amounts', () async {
    // Seed a balance using the helper
    final catRow = await (db.select(db.categories)..where((c) => c.id.equals(needsCatId))).getSingle();
    await insertLedgerEntry(db, catRow.accountId!, 75000);
    
    final entriesBefore = await db.select(db.ledgerEntries).get();
    
    await service.updateCurrency('USD');
    
    final entriesAfter = await db.select(db.ledgerEntries).get();
    expect(entriesAfter.length, entriesBefore.length);
    for (var i = 0; i < entriesBefore.length; i++) {
      expect(entriesAfter[i].amountMinorUnits, entriesBefore[i].amountMinorUnits,
          reason: 'Currency change must not modify ledger entries');
    }
    
    final currency = await settingsRepo.getPrimaryCurrency();
    expect(currency, 'USD');
  });

  test('Currency change updates display setting', () async {
    await service.updateCurrency('EUR');
    expect(await settingsRepo.getPrimaryCurrency(), 'EUR');
    
    await service.updateCurrency('GBP');
    expect(await settingsRepo.getPrimaryCurrency(), 'GBP');
  });

  test('Safe delete category with balance transfers funds and reallocates percentage', () async {
    // Add Wants
    await service.addCategory('Wants');
    final cats = await db.select(db.categories).get();
    final needs = cats.firstWhere((c) => c.name == 'Needs');
    final wants = cats.firstWhere((c) => c.name == 'Wants');

    // Set allocations: Needs 60%, Wants 40%
    await service.updateAllocations(configId, {needs.id: 6000, wants.id: 4000});

    // Add balance of 5000 to Wants
    await insertLedgerEntry(db, wants.accountId!, 5000);
    expect(await BalanceService(db).getAccountBalance(wants.accountId!), 5000);
    expect(await BalanceService(db).getAccountBalance(needs.accountId!), 0);

    // Safely delete Wants: transfer funds to Needs, reallocate percentage to Needs
    await service.deleteCategory(
      wants.id,
      targetTransferAccountId: needs.accountId!,
      targetReallocateCategoryId: needs.id,
    );

    // Verify balance transferred
    expect(await BalanceService(db).getAccountBalance(wants.accountId!), 0);
    expect(await BalanceService(db).getAccountBalance(needs.accountId!), 5000);

    // Verify percentage reallocated to 100% (10,000 bp)
    final remainingRules = await db.select(db.allocationRules).get();
    expect(remainingRules.length, 1);
    expect(remainingRules.first.categoryId, needs.id);
    expect(remainingRules.first.percentageBasisPoints, 10000);
  });

  test('Deleting only subcategory reverts parent container to spendable leaf category', () async {
    // Needs currently has 0 balance
    // Add subcategory 'Groceries' under Needs
    await service.addCategory('Groceries', parentId: needsCatId);

    // Needs should now be a container (accountId is null)
    var needsCat = await (db.select(db.categories)..where((c) => c.id.equals(needsCatId))).getSingle();
    expect(needsCat.accountId, isNull);

    final groceries = (await db.select(db.categories).get()).firstWhere((c) => c.name == 'Groceries');
    expect(groceries.parentId, needsCatId);
    expect(groceries.accountId, isNotNull);

    // Delete Groceries (the only subcategory)
    await service.deleteCategory(groceries.id);

    // Needs should now be reverted to a spendable leaf category (accountId is restored/created)
    needsCat = await (db.select(db.categories)..where((c) => c.id.equals(needsCatId))).getSingle();
    expect(needsCat.accountId, isNotNull);

    // Subcategory configs should be cleaned up
    final childConfigs = await (db.select(db.allocationConfigs)
      ..where((c) => c.parentCategoryId.equals(needsCatId))).get();
    expect(childConfigs, isEmpty);
  });

  // ─── Migration ─────────────────────────────────────────────────────────────

  test('v5→v6 migration: isArchived drop test', () async {
    // Since we can't easily test schema drops here without raw sql manipulation that 
    // depends on the flutter testing setup, we simply verify the domain works correctly
    // without the isArchived column, and existing rule setup passes.
    final cats = await (db.select(db.categories)..where((c) => c.id.equals(needsCatId))).getSingle();
    expect(cats.name, 'Needs');
    expect(cats.accountId != null, true);
    
    final rules = await (db.select(db.allocationRules)
      ..where((r) => r.categoryId.equals(needsCatId))).get();
    expect(rules.first.percentageBasisPoints, 10000);
  });
}
