import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alloc/core/database/database.dart';
import 'package:alloc/core/database/repositories/transaction_repository.dart';
import 'package:alloc/core/database/repositories/category_repository.dart';
import 'package:alloc/core/database/tables/accounts.dart';
import 'package:alloc/core/database/tables/app_settings.dart';
import 'package:alloc/core/domain/money.dart';
import 'package:alloc/core/domain/transaction.dart';
import 'package:alloc/core/domain/category.dart';
import 'package:alloc/core/domain/goal.dart';
import 'package:alloc/core/services/financial_service.dart';
import 'package:alloc/core/services/balance_service.dart';
import 'package:alloc/core/services/goal_service.dart';
import 'package:alloc/core/services/transaction_service.dart';
import 'package:drift/native.dart';

void main() {
  late AppDatabase db;
  late TransactionRepository transactionRepo;
  late CategoryRepository categoryRepo;
  late BalanceService balanceService;
  late FinancialService financialService;
  late GoalService goalService;
  late TransactionService transactionService;

  setUp(() async {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));
    transactionRepo = TransactionRepository(db);
    categoryRepo = CategoryRepository(db);
    balanceService = BalanceService(db);
    financialService = FinancialService(
      db: db,
      transactionRepo: transactionRepo,
      balanceService: balanceService,
    );
    goalService = GoalService(db, balanceService);
    transactionService = TransactionService(transactionRepo);

    // Setup base accounts and categories for tests
    await db.into(db.accounts).insert(AccountsCompanion.insert(id: 'acc_ext_source', type: AccountType.external, name: 'Salary Source', createdAt: DateTime.now(), updatedAt: DateTime.now()));
    await db.into(db.accounts).insert(AccountsCompanion.insert(id: 'acc_ext_sink', type: AccountType.external, name: 'Grocery Store', createdAt: DateTime.now(), updatedAt: DateTime.now()));
    
    await db.into(db.accounts).insert(AccountsCompanion.insert(id: 'acc_int_food', type: AccountType.internal, name: 'Food Account', createdAt: DateTime.now(), updatedAt: DateTime.now()));
    await db.into(db.accounts).insert(AccountsCompanion.insert(id: 'acc_int_rent', type: AccountType.internal, name: 'Rent Account', createdAt: DateTime.now(), updatedAt: DateTime.now()));
    await db.into(db.accounts).insert(AccountsCompanion.insert(id: 'acc_int_goals', type: AccountType.internal, name: 'Goals Account', createdAt: DateTime.now(), updatedAt: DateTime.now()));

    // Parent container (no account)
    await categoryRepo.saveCategory(const Category(id: 'cat_necessities', name: 'Necessities', parentId: null));
    
    // Spendable leaves
    await categoryRepo.saveCategory(const Category(id: 'cat_food', name: 'Food', parentId: 'cat_necessities'), accountId: 'acc_int_food');
    await categoryRepo.saveCategory(const Category(id: 'cat_rent', name: 'Rent', parentId: 'cat_necessities'), accountId: 'acc_int_rent');
    await categoryRepo.saveCategory(const Category(id: 'cat_goals', name: 'Goals', parentId: null), accountId: 'acc_int_goals');

    // Allocation Config
    await db.into(db.allocationConfigs).insert(AllocationConfigsCompanion.insert(
      id: 'cfg_root', name: 'Default', createdAt: DateTime.now(), updatedAt: DateTime.now()
    ));

    // Allocation Rules (60% Rent, 20% Food, 20% Goals)
    await db.into(db.allocationRules).insert(AllocationRulesCompanion.insert(
      id: 'rule1', configId: 'cfg_root', categoryId: 'cat_rent', percentageBasisPoints: 6000, sortOrder: 1, createdAt: DateTime.now(), updatedAt: DateTime.now()
    ));
    await db.into(db.allocationRules).insert(AllocationRulesCompanion.insert(
      id: 'rule2', configId: 'cfg_root', categoryId: 'cat_food', percentageBasisPoints: 2000, sortOrder: 2, createdAt: DateTime.now(), updatedAt: DateTime.now()
    ));
    await db.into(db.allocationRules).insert(AllocationRulesCompanion.insert(
      id: 'rule3', configId: 'cfg_root', categoryId: 'cat_goals', percentageBasisPoints: 2000, sortOrder: 3, createdAt: DateTime.now(), updatedAt: DateTime.now()
    ));
    // Store goals_category_id in app_settings so the engine intercepts Goals for tier-2 allocation
    await db.into(db.appSettings).insert(
      AppSettingsCompanion.insert(key: AppSettingsKeys.goalsCategoryId, value: 'cat_goals'));
  });

  tearDown(() async {
    await db.close();
  });

  test('1. Income fan-out: one income transaction with multiple allocation ledger entries produces exactly ONE history row', () async {
    // We already have 3 splits (Rent 60%, Food 20%, Goals 20%)
    final tx = FinancialTransaction(id: 'tx_1', type: TransactionType.income, amount: Money(1000), date: DateTime.now(), createdAt: DateTime.now(), updatedAt: DateTime.now());
    await financialService.addIncome(transaction: tx, externalSourceAccountId: 'acc_ext_source');

    final history = await transactionService.watchTransactionHistory().first;
    expect(history.length, 1); // Exactly one row!
    final entry = history.first;
    expect(entry.id, 'tx_1');
    expect(entry.type, TransactionType.income);
    expect(entry.amountMinorUnits, 1000);
    expect(entry.sourceName, 'Salary Source');
    expect(entry.destinationName, null); // We don't identify a single destination for fan-out income
  });

  test('2. Expense source/destination resolution', () async {
    final txInc = FinancialTransaction(id: 'tx_inc', type: TransactionType.income, amount: Money(1000), date: DateTime.now(), createdAt: DateTime.now(), updatedAt: DateTime.now());
    await financialService.addIncome(transaction: txInc, externalSourceAccountId: 'acc_ext_source');

    final txExp = FinancialTransaction(id: 'tx_exp', type: TransactionType.expense, amount: Money(100), date: DateTime.now(), createdAt: DateTime.now(), updatedAt: DateTime.now());
    await financialService.addExpense(transaction: txExp, categoryId: 'cat_rent', externalSinkAccountId: 'acc_ext_sink');

    final history = await transactionService.watchTransactionHistory().first;
    
    final expEntry = history.firstWhere((t) => t.id == 'tx_exp');
    expect(expEntry.type, TransactionType.expense);
    expect(expEntry.sourceName, 'Rent'); // Source is the category from which money left
    expect(expEntry.destinationName, 'Grocery Store'); // Destination is the external sink
  });

  test('3. Category -> Category transfer', () async {
    final txInc = FinancialTransaction(id: 'tx_inc2', type: TransactionType.income, amount: Money(1000), date: DateTime.now(), createdAt: DateTime.now(), updatedAt: DateTime.now());
    await financialService.addIncome(transaction: txInc, externalSourceAccountId: 'acc_ext_source');

    final txTra = FinancialTransaction(id: 'tx_tra', type: TransactionType.transfer, amount: Money(50), date: DateTime.now(), createdAt: DateTime.now(), updatedAt: DateTime.now());
    await financialService.transfer(transaction: txTra, sourceCategoryId: 'cat_rent', destinationCategoryId: 'cat_food');

    final history = await transactionService.watchTransactionHistory().first;
    final traEntry = history.firstWhere((t) => t.id == 'tx_tra');
    expect(traEntry.type, TransactionType.transfer);
    expect(traEntry.sourceName, 'Rent');
    expect(traEntry.destinationName, 'Food');
  });

  test('4-7. Transfers involving Goals', () async {
    // Setup Goals manually for simplicity
    await db.into(db.accounts).insert(AccountsCompanion.insert(id: 'acc_goal_1', type: AccountType.internal, name: 'Goal 1 Acc', createdAt: DateTime.now(), updatedAt: DateTime.now()));
    await db.into(db.accounts).insert(AccountsCompanion.insert(id: 'acc_goal_2', type: AccountType.internal, name: 'Goal 2 Acc', createdAt: DateTime.now(), updatedAt: DateTime.now()));
    await db.into(db.goals).insert(GoalsCompanion.insert(id: 'goal_1', accountId: 'acc_goal_1', name: 'Goal A', allocationBasisPoints: 5000, targetAmountMinorUnits: 1000, createdAt: DateTime.now(), updatedAt: DateTime.now()));
    await db.into(db.goals).insert(GoalsCompanion.insert(id: 'goal_2', accountId: 'acc_goal_2', name: 'Goal B', allocationBasisPoints: 5000, targetAmountMinorUnits: 1000, createdAt: DateTime.now(), updatedAt: DateTime.now()));

    final txInc = FinancialTransaction(id: 'tx_inc3', type: TransactionType.income, amount: Money(1000), date: DateTime.now(), createdAt: DateTime.now(), updatedAt: DateTime.now());
    await financialService.addIncome(transaction: txInc, externalSourceAccountId: 'acc_ext_source');

    // Goal A received 100, Rent received 600
    // Goal -> Category
    final txTra1 = FinancialTransaction(id: 'tx_tra1', type: TransactionType.transfer, amount: Money(10), date: DateTime.now(), createdAt: DateTime.now(), updatedAt: DateTime.now());
    await financialService.transferByAccount(transaction: txTra1, sourceAccountId: 'acc_goal_1', destinationAccountId: 'acc_int_rent');
    
    // Category -> Goal
    final txTra2 = FinancialTransaction(id: 'tx_tra2', type: TransactionType.transfer, amount: Money(10), date: DateTime.now(), createdAt: DateTime.now(), updatedAt: DateTime.now());
    await financialService.transferByAccount(transaction: txTra2, sourceAccountId: 'acc_int_rent', destinationAccountId: 'acc_goal_1');

    // Goal -> Goal
    final txTra3 = FinancialTransaction(id: 'tx_tra3', type: TransactionType.transfer, amount: Money(10), date: DateTime.now(), createdAt: DateTime.now(), updatedAt: DateTime.now());
    await financialService.transferByAccount(transaction: txTra3, sourceAccountId: 'acc_goal_1', destinationAccountId: 'acc_goal_2');

    // Unallocated Goals -> Goal
    await db.into(db.ledgerEntries).insert(LedgerEntriesCompanion.insert(id: 'le_unalloc', transactionId: 'tx_inc3', accountId: 'acc_int_goals', amountMinorUnits: 100, createdAt: DateTime.now()));

    final txTra4 = FinancialTransaction(id: 'tx_tra4', type: TransactionType.transfer, amount: Money(10), date: DateTime.now(), createdAt: DateTime.now(), updatedAt: DateTime.now());
    await financialService.transferByAccount(transaction: txTra4, sourceAccountId: 'acc_int_goals', destinationAccountId: 'acc_goal_1');

    final history = await transactionService.watchTransactionHistory().first;
    
    final t4 = history.firstWhere((t) => t.id == 'tx_tra4');
    expect(t4.sourceName, 'Unallocated Goals');
    expect(t4.destinationName, 'Goal A');

    final t3 = history.firstWhere((t) => t.id == 'tx_tra3');
    expect(t3.sourceName, 'Goal A');
    expect(t3.destinationName, 'Goal B');

    final t2 = history.firstWhere((t) => t.id == 'tx_tra2');
    expect(t2.sourceName, 'Rent');
    expect(t2.destinationName, 'Goal A');

    final t1 = history.firstWhere((t) => t.id == 'tx_tra1');
    expect(t1.sourceName, 'Goal A');
    expect(t1.destinationName, 'Rent');
  });

  test('8. Empty transaction history', () async {
    final history = await transactionService.watchTransactionHistory().first;
    expect(history, isEmpty);
  });

  test('9. Same-date deterministic ordering', () async {
    final date = DateTime(2026, 1, 1);
    final tx1 = FinancialTransaction(id: 'tx_1', type: TransactionType.income, amount: Money(100), date: date, createdAt: DateTime(2026, 1, 1, 10, 0), updatedAt: date);
    final tx2 = FinancialTransaction(id: 'tx_2', type: TransactionType.income, amount: Money(200), date: date, createdAt: DateTime(2026, 1, 1, 11, 0), updatedAt: date);
    
    await financialService.addIncome(transaction: tx1, externalSourceAccountId: 'acc_ext_source');
    await financialService.addIncome(transaction: tx2, externalSourceAccountId: 'acc_ext_source');

    final history = await transactionService.watchTransactionHistory().first;
    expect(history[0].id, 'tx_2'); // tx2 created later
    expect(history[1].id, 'tx_1');
  });

  test('10. Failed/rolled-back financial operation does not appear in history', () async {
    final txExp = FinancialTransaction(id: 'tx_exp', type: TransactionType.expense, amount: Money(100), date: DateTime.now(), createdAt: DateTime.now(), updatedAt: DateTime.now());
    
    // Will fail due to insufficient balance
    try {
      await financialService.addExpense(transaction: txExp, categoryId: 'cat_rent', externalSinkAccountId: 'acc_ext_sink');
    } catch (_) {}

    final history = await transactionService.watchTransactionHistory().first;
    expect(history, isEmpty);
  });
}
