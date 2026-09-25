import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alloc/core/database/database.dart';
import 'package:alloc/core/database/repositories/transaction_repository.dart';
import 'package:alloc/core/database/repositories/category_repository.dart';
import 'package:alloc/core/database/tables/accounts.dart';
import 'package:alloc/core/domain/errors.dart';
import 'package:alloc/core/domain/money.dart';
import 'package:alloc/core/domain/transaction.dart';
import 'package:alloc/core/domain/category.dart';
import 'package:alloc/core/domain/goal.dart';
import 'package:alloc/core/services/financial_service.dart';
import 'package:alloc/core/services/balance_service.dart';
import 'package:alloc/core/services/goal_service.dart';
import 'package:drift/native.dart';

void main() {
  late AppDatabase db;
  late TransactionRepository transactionRepo;
  late CategoryRepository categoryRepo;
  late BalanceService balanceService;
  late FinancialService financialService;
  late GoalService goalService;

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

    // Setup base accounts and categories for tests
    await db.into(db.accounts).insert(AccountsCompanion.insert(id: 'acc_ext_source', type: AccountType.external, name: 'Salary Source', createdAt: DateTime.now(), updatedAt: DateTime.now()));
    await db.into(db.accounts).insert(AccountsCompanion.insert(id: 'acc_ext_sink', type: AccountType.external, name: 'Grocery Store', createdAt: DateTime.now(), updatedAt: DateTime.now()));
    
    await db.into(db.accounts).insert(AccountsCompanion.insert(id: 'acc_int_food', type: AccountType.internal, name: 'Food Account', createdAt: DateTime.now(), updatedAt: DateTime.now()));
    await db.into(db.accounts).insert(AccountsCompanion.insert(id: 'acc_int_rent', type: AccountType.internal, name: 'Rent Account', createdAt: DateTime.now(), updatedAt: DateTime.now()));

    // Parent container (no account)
    await categoryRepo.saveCategory(const Category(id: 'cat_necessities', name: 'Necessities', parentId: null));
    
    // Spendable leaves
    await categoryRepo.saveCategory(const Category(id: 'cat_food', name: 'Food', parentId: 'cat_necessities'), accountId: 'acc_int_food');
    await categoryRepo.saveCategory(const Category(id: 'cat_rent', name: 'Rent', parentId: 'cat_necessities'), accountId: 'acc_int_rent');

    // Allocation Config
    await db.into(db.allocationConfigs).insert(AllocationConfigsCompanion.insert(
      id: 'cfg_root', name: 'Default', createdAt: DateTime.now(), updatedAt: DateTime.now()
    ));

    // Allocation Rules (60% Rent, 40% Food)
    await db.into(db.allocationRules).insert(AllocationRulesCompanion.insert(
      id: 'rule1', configId: 'cfg_root', categoryId: 'cat_rent', percentageBasisPoints: 6000, sortOrder: 1, createdAt: DateTime.now(), updatedAt: DateTime.now()
    ));
    await db.into(db.allocationRules).insert(AllocationRulesCompanion.insert(
      id: 'rule2', configId: 'cfg_root', categoryId: 'cat_food', percentageBasisPoints: 4000, sortOrder: 2, createdAt: DateTime.now(), updatedAt: DateTime.now()
    ));
  });

  tearDown(() async {
    await db.close();
  });

  test('Income increases total internal balance by exact amount', () async {
    final date = DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true);
    final tx = FinancialTransaction(id: 'tx_inc_1', type: TransactionType.income, amount: Money(1000), date: date, createdAt: date, updatedAt: date);
    
    await financialService.addIncome(transaction: tx, externalSourceAccountId: 'acc_ext_source');

    final totalInternal = await balanceService.getTotalInternalBalance();
    expect(totalInternal, 1000);

    // Rent gets 600, Food gets 400
    expect(await balanceService.getCategoryBalance('cat_rent'), 600);
    expect(await balanceService.getCategoryBalance('cat_food'), 400);

    // Stats
    expect(await balanceService.getTotalIncome(), 1000);
    expect(await balanceService.getTotalExpenses(), 0);
  });

  test('Expense decreases total internal balance by exact amount', () async {
    final date = DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true);
    
    // Initial income
    await financialService.addIncome(
      transaction: FinancialTransaction(id: 'tx_inc_1', type: TransactionType.income, amount: Money(1000), date: date, createdAt: date, updatedAt: date),
      externalSourceAccountId: 'acc_ext_source'
    );

    // Expense
    await financialService.addExpense(
      transaction: FinancialTransaction(id: 'tx_exp_1', type: TransactionType.expense, amount: Money(150), date: date, createdAt: date, updatedAt: date),
      categoryId: 'cat_food',
      externalSinkAccountId: 'acc_ext_sink'
    );

    final totalInternal = await balanceService.getTotalInternalBalance();
    expect(totalInternal, 1000 - 150); // 850
    expect(await balanceService.getCategoryBalance('cat_food'), 400 - 150); // 250

    expect(await balanceService.getTotalExpenses(), 150);
  });

  test('Transfer leaves total internal balance unchanged', () async {
    final date = DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true);
    
    await financialService.addIncome(
      transaction: FinancialTransaction(id: 'tx_inc_1', type: TransactionType.income, amount: Money(1000), date: date, createdAt: date, updatedAt: date),
      externalSourceAccountId: 'acc_ext_source'
    );

    await financialService.transfer(
      transaction: FinancialTransaction(id: 'tx_tra_1', type: TransactionType.transfer, amount: Money(100), date: date, createdAt: date, updatedAt: date),
      sourceCategoryId: 'cat_rent',
      destinationCategoryId: 'cat_food'
    );

    final totalInternal = await balanceService.getTotalInternalBalance();
    expect(totalInternal, 1000); // Unchanged

    // Rent was 600 -> 500. Food was 400 -> 500.
    expect(await balanceService.getCategoryBalance('cat_rent'), 500);
    expect(await balanceService.getCategoryBalance('cat_food'), 500);

    // Stats unchanged
    expect(await balanceService.getTotalIncome(), 1000);
    expect(await balanceService.getTotalExpenses(), 0);
  });

  test('Overdraft throws InsufficientBalanceException and prevents state change', () async {
    final date = DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true);
    
    await financialService.addIncome(
      transaction: FinancialTransaction(id: 'tx_inc_1', type: TransactionType.income, amount: Money(100), date: date, createdAt: date, updatedAt: date),
      externalSourceAccountId: 'acc_ext_source'
    );

    // Rent has 60. Try to spend 70.
    expect(
      () => financialService.addExpense(
        transaction: FinancialTransaction(id: 'tx_exp_1', type: TransactionType.expense, amount: Money(70), date: date, createdAt: date, updatedAt: date),
        categoryId: 'cat_rent',
        externalSinkAccountId: 'acc_ext_sink'
      ),
      throwsA(isA<InsufficientBalanceException>())
    );

    expect(await balanceService.getCategoryBalance('cat_rent'), 60); // Unchanged
  });

  test('Idempotency allows exact retry, throws on conflict', () async {
    final date = DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true);
    final tx = FinancialTransaction(id: 'tx_inc_1', type: TransactionType.income, amount: Money(100), date: date, createdAt: date, updatedAt: date);
    
    await financialService.addIncome(transaction: tx, externalSourceAccountId: 'acc_ext_source');
    
    // Retry exact identical
    await financialService.addIncome(transaction: tx, externalSourceAccountId: 'acc_ext_source');
    
    expect(await balanceService.getTotalIncome(), 100); // Not duplicated

    // Change amount (conflict)
    final txConflict = FinancialTransaction(id: 'tx_inc_1', type: TransactionType.income, amount: Money(200), date: date, createdAt: date, updatedAt: date);
    
    expect(
      () => financialService.addIncome(transaction: txConflict, externalSourceAccountId: 'acc_ext_source'),
      throwsA(isA<TransactionConflictException>())
    );
  });

  test('Goal account is created and tracked independently', () async {
    await goalService.saveAllGoals(
      toUpdate: [],
      toCreate: Goal(
        id: 'goal1', accountId: 'acc_goal1', name: 'New Laptop', allocationBasisPoints: 10000, targetAmount: Money(1000), deadline: null
      )
    );

    final goalBalance = await balanceService.getAccountBalance('acc_goal1');
    expect(goalBalance, 0); // Starts at 0
  });

  test('Cannot spend from parent category', () async {
    final date = DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true);
    
    expect(
      () => financialService.addExpense(
        transaction: FinancialTransaction(id: 'tx_exp_1', type: TransactionType.expense, amount: Money(10), date: date, createdAt: date, updatedAt: date),
        categoryId: 'cat_necessities', // Parent category
        externalSinkAccountId: 'acc_ext_sink'
      ),
      throwsA(isA<InvalidCategoryException>())
    );
  });
}
