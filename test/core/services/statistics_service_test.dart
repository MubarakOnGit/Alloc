import 'package:alloc/core/database/database.dart';
import 'package:alloc/core/database/tables/accounts.dart';
import 'package:alloc/core/domain/transaction.dart';
import 'package:alloc/core/services/balance_service.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late BalanceService balanceService;

  setUp(() async {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));
    balanceService = BalanceService(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('Statistics exact date boundary test (half-open interval)', () async {
    // We manually insert into drift to bypass FinancialService logic which uses DateTime.now()
    final t1 = DateTime(2026, 9, 1, 0, 0, 0); // start
    final t2 = DateTime(2026, 9, 1, 23, 59, 59); // before end
    final t3 = DateTime(2026, 9, 2, 0, 0, 0); // exact end (should be excluded)
    final t0 = DateTime(2026, 8, 31, 23, 59, 59); // before start (should be excluded)

    await db.into(db.transactions).insert(TransactionsCompanion.insert(id: 'tx0', type: TransactionType.income, amountMinorUnits: 100, date: t0, createdAt: t0, updatedAt: t0));
    await db.into(db.transactions).insert(TransactionsCompanion.insert(id: 'tx1', type: TransactionType.income, amountMinorUnits: 100, date: t1, createdAt: t1, updatedAt: t1));
    await db.into(db.transactions).insert(TransactionsCompanion.insert(id: 'tx2', type: TransactionType.income, amountMinorUnits: 100, date: t2, createdAt: t2, updatedAt: t2));
    await db.into(db.transactions).insert(TransactionsCompanion.insert(id: 'tx3', type: TransactionType.income, amountMinorUnits: 100, date: t3, createdAt: t3, updatedAt: t3));

    final start = DateTime(2026, 9, 1, 0, 0, 0);
    final end = DateTime(2026, 9, 2, 0, 0, 0);
    
    final income = await balanceService.getTotalIncome(start: start, end: end);
    // Should only include tx1 and tx2 = 200
    expect(income, 200);
  });
}
