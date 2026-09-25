import 'package:drift/drift.dart';
import '../database/database.dart';
import '../database/tables/accounts.dart';
import '../domain/transaction.dart';

class CategorySpending {
  final String categoryId;
  final String categoryName;
  final int totalAmountMinorUnits;

  CategorySpending(this.categoryId, this.categoryName, this.totalAmountMinorUnits);
}

class BalanceService {
  final AppDatabase db;

  BalanceService(this.db);

  /// Returns the sum of all ledger entries for a specific account.
  Future<int> getAccountBalance(String accountId) async {
    final amountExp = db.ledgerEntries.amountMinorUnits.sum();
    final query = db.selectOnly(db.ledgerEntries)
      ..addColumns([amountExp])
      ..where(db.ledgerEntries.accountId.equals(accountId));
      
    final result = await query.getSingle();
    return result.read(amountExp) ?? 0;
  }

  /// Returns the balance of the internal account associated with the category.
  Future<int> getCategoryBalance(String categoryId) async {
    final category = await (db.select(db.categories)
      ..where((c) => c.id.equals(categoryId))).getSingleOrNull();
      
    if (category == null || category.accountId == null) {
      return 0; // Or throw depending on strictness. Returning 0 is safe for non-spendable categories.
    }
    
    return getAccountBalance(category.accountId!);
  }

  /// Returns a map of categoryId -> balance for all spendable categories in a single query.
  Future<Map<String, int>> getAllCategoryBalances() async {
    final amountExp = db.ledgerEntries.amountMinorUnits.sum();
    
    final query = db.selectOnly(db.ledgerEntries)
      ..addColumns([db.categories.id, amountExp])
      ..join([
        innerJoin(db.categories, db.categories.accountId.equalsExp(db.ledgerEntries.accountId)),
      ])
      ..groupBy([db.categories.id]);
      
    final results = await query.get();
    
    final map = <String, int>{};
    for (final row in results) {
      final id = row.read(db.categories.id);
      final sum = row.read(amountExp) ?? 0;
      if (id != null) {
        map[id] = sum;
      }
    }
    return map;
  }

  /// Returns the sum of balances across all internal accounts (Total Alloc Money).
  Future<int> getTotalInternalBalance() async {
    final amountExp = db.ledgerEntries.amountMinorUnits.sum();
    
    final query = db.selectOnly(db.ledgerEntries)
      ..addColumns([amountExp])
      ..join([
        innerJoin(db.accounts, db.accounts.id.equalsExp(db.ledgerEntries.accountId))
      ])
      ..where(db.accounts.type.equals(AccountType.internal.index));
      
    final result = await query.getSingle();
    return result.read(amountExp) ?? 0;
  }

  /// Returns the sum of all actual income transaction amounts.
  Future<int> getTotalIncome({DateTime? start, DateTime? end}) async {
    final amountExp = db.transactions.amountMinorUnits.sum();
    final query = db.selectOnly(db.transactions)
      ..addColumns([amountExp])
      ..where(db.transactions.type.equals(TransactionType.income.index));
      
    if (start != null) query.where(db.transactions.date.isBiggerOrEqualValue(start));
    if (end != null) query.where(db.transactions.date.isSmallerThanValue(end));
      
    final result = await query.getSingle();
    return result.read(amountExp) ?? 0;
  }

  /// Returns the sum of all actual expense transaction amounts.
  Future<int> getTotalExpenses({DateTime? start, DateTime? end}) async {
    final amountExp = db.transactions.amountMinorUnits.sum();
    final query = db.selectOnly(db.transactions)
      ..addColumns([amountExp])
      ..where(db.transactions.type.equals(TransactionType.expense.index));
      
    if (start != null) query.where(db.transactions.date.isBiggerOrEqualValue(start));
    if (end != null) query.where(db.transactions.date.isSmallerThanValue(end));
      
    final result = await query.getSingle();
    return result.read(amountExp) ?? 0;
  }

  /// Returns the expense breakdown by category within an optional date range.
  Future<List<CategorySpending>> getExpenseByCategory({DateTime? start, DateTime? end}) async {
    final amountExp = db.ledgerEntries.amountMinorUnits.sum();
    final query = db.selectOnly(db.ledgerEntries)
      ..addColumns([db.categories.id, db.categories.name, amountExp])
      ..join([
        innerJoin(db.transactions, db.transactions.id.equalsExp(db.ledgerEntries.transactionId)),
        innerJoin(db.categories, db.categories.accountId.equalsExp(db.ledgerEntries.accountId)),
      ])
      ..where(db.transactions.type.equals(TransactionType.expense.index))
      ..groupBy([db.categories.id]);
      
    if (start != null) query.where(db.transactions.date.isBiggerOrEqualValue(start));
    if (end != null) query.where(db.transactions.date.isSmallerThanValue(end));

    final results = await query.get();
    
    return results.map((row) {
      final id = row.read(db.categories.id)!;
      final name = row.read(db.categories.name)!;
      // Ledger entries for internal accounts on expenses are negative, negate them for display
      final total = -(row.read(amountExp) ?? 0);
      return CategorySpending(id, name, total);
    }).toList();
  }
}
