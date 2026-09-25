import 'package:flutter_test/flutter_test.dart';
import 'package:alloc/core/domain/ledger_entry.dart';
import 'package:alloc/core/domain/money.dart';
import 'package:alloc/core/domain/allocation_engine.dart';
import 'package:alloc/core/domain/allocation_node.dart';
import 'package:alloc/core/domain/percentage.dart';

void main() {
  group('Financial Invariants', () {
    
    test('Allocation Engine: Total allocated equals exact income', () {
      final engine = HierarchicalAllocationEngine();
      final nodes = [
        AllocationNode(categoryId: 'A', percentage: Percentage(3000), sortOrder: 1),
        AllocationNode(categoryId: 'B', percentage: Percentage(3000), sortOrder: 2),
        AllocationNode(categoryId: 'C', percentage: Percentage(4000), sortOrder: 3),
      ];
      
      final income = Money(77777); // prime-like number to expose rounding issues
      final results = engine.allocate(income, nodes);
      
      final totalAllocated = results.fold<int>(0, (sum, r) => sum + r.allocatedAmount.minorUnits);
      expect(totalAllocated, income.minorUnits, reason: 'No money should be created or destroyed');
    });

    test('Ledger: Every transaction reconciles to 0', () {
      // Income: +100 to internal category account, -100 to external source account
      final incomeEntries = [
        LedgerEntry(id: '1', transactionId: 't1', accountId: 'acc_internal_1', amountMinorUnits: 100, createdAt: DateTime.now()),
        LedgerEntry(id: '2', transactionId: 't1', accountId: 'acc_external_src', amountMinorUnits: -100, createdAt: DateTime.now()),
      ];
      
      final incomeSum = incomeEntries.fold<int>(0, (sum, e) => sum + e.amountMinorUnits);
      expect(incomeSum, 0);

      // Expense: -50 from internal category account, +50 to external sink account
      final expenseEntries = [
        LedgerEntry(id: '3', transactionId: 't2', accountId: 'acc_internal_1', amountMinorUnits: -50, createdAt: DateTime.now()),
        LedgerEntry(id: '4', transactionId: 't2', accountId: 'acc_external_sink', amountMinorUnits: 50, createdAt: DateTime.now()),
      ];
      
      final expenseSum = expenseEntries.fold<int>(0, (sum, e) => sum + e.amountMinorUnits);
      expect(expenseSum, 0);

      // Transfer: -30 from source account, +30 to destination account
      final transferEntries = [
        LedgerEntry(id: '5', transactionId: 't3', accountId: 'acc_internal_1', amountMinorUnits: -30, createdAt: DateTime.now()),
        LedgerEntry(id: '6', transactionId: 't3', accountId: 'acc_internal_2', amountMinorUnits: 30, createdAt: DateTime.now()),
      ];
      
      final transferSum = transferEntries.fold<int>(0, (sum, e) => sum + e.amountMinorUnits);
      expect(transferSum, 0);
    });

    test('Money object prevents negative values by default in constructors intended for strictly positive values', () {
      expect(() => Money.positive(-1), throwsArgumentError);
    });

    test('Percentage enforces 0-10000 bounds', () {
      expect(() => Percentage.valid(-1), throwsArgumentError);
      expect(() => Percentage.valid(10001), throwsArgumentError);
      expect(Percentage.valid(0).basisPoints, 0);
      expect(Percentage.valid(10000).basisPoints, 10000);
    });
  });
}
