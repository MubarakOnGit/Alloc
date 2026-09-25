import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alloc/core/database/database.dart';
import 'package:alloc/core/database/repositories/transaction_repository.dart';
import 'package:alloc/core/database/tables/accounts.dart';
import 'package:alloc/core/domain/transaction.dart';
import 'package:alloc/core/domain/ledger_entry.dart' as domain;
import 'package:alloc/core/domain/money.dart';
import 'package:drift/native.dart';

void main() {
  late AppDatabase db;
  late TransactionRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));
    repo = TransactionRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('successful save creates transaction and ledger entries', () async {
    // We need to create accounts first due to FK constraints
    await db.into(db.accounts).insert(AccountsCompanion.insert(
      id: 'acc1', type: AccountType.internal, name: 'Acc 1', createdAt: DateTime.now(), updatedAt: DateTime.now()
    ));
    await db.into(db.accounts).insert(AccountsCompanion.insert(
      id: 'acc2', type: AccountType.external, name: 'Acc 2', createdAt: DateTime.now(), updatedAt: DateTime.now()
    ));

    final date = DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true);
    final tx = FinancialTransaction(
      id: 'tx1',
      type: TransactionType.income,
      amount: Money(100),
      date: date,
      createdAt: date,
      updatedAt: date,
    );

    final entries = [
      domain.LedgerEntry(
        id: 'le1', transactionId: 'tx1', accountId: 'acc1', amountMinorUnits: 100, createdAt: date,
      ),
      domain.LedgerEntry(
        id: 'le2', transactionId: 'tx1', accountId: 'acc2', amountMinorUnits: -100, createdAt: date,
      ),
    ];

    await repo.saveTransaction(tx, entries);

    final savedTx = await (db.select(db.transactions)..where((t) => t.id.equals('tx1'))).getSingle();
    expect(savedTx.id, 'tx1');
    expect(savedTx.amountMinorUnits, 100); // Exact minor unit round trip

    final savedEntries = await (db.select(db.ledgerEntries)..where((e) => e.transactionId.equals('tx1'))).get();
    expect(savedEntries.length, 2);
  });

  test('idempotency: exact same payload does not duplicate', () async {
    await db.into(db.accounts).insert(AccountsCompanion.insert(
      id: 'acc1', type: AccountType.internal, name: 'Acc 1', createdAt: DateTime.now(), updatedAt: DateTime.now()
    ));

    final date = DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true);
    final tx = FinancialTransaction(
      id: 'tx1', type: TransactionType.income, amount: Money(100), date: date, createdAt: date, updatedAt: date,
    );

    final entries = [
      domain.LedgerEntry(
        id: 'le1', transactionId: 'tx1', accountId: 'acc1', amountMinorUnits: 100, createdAt: date,
      ),
    ];

    await repo.saveTransaction(tx, entries);
    
    // Retry exact same transaction
    await repo.saveTransaction(tx, entries);

    // Should only have 1 transaction and 1 ledger entry (no duplicates)
    final savedTx = await (db.select(db.transactions)..where((t) => t.id.equals('tx1'))).get();
    expect(savedTx.length, 1);
    
    final savedEntries = await (db.select(db.ledgerEntries)..where((e) => e.transactionId.equals('tx1'))).get();
    expect(savedEntries.length, 1);
  });

  test('conflict: different payload throws TransactionConflictException', () async {
    await db.into(db.accounts).insert(AccountsCompanion.insert(
      id: 'acc1', type: AccountType.internal, name: 'Acc 1', createdAt: DateTime.now(), updatedAt: DateTime.now()
    ));

    final date = DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true);

    final tx1 = FinancialTransaction(
      id: 'tx1', type: TransactionType.income, amount: Money(100), date: date, createdAt: date, updatedAt: date,
    );
    final entries = [
      domain.LedgerEntry(id: 'le1', transactionId: 'tx1', accountId: 'acc1', amountMinorUnits: 100, createdAt: date),
    ];
    await repo.saveTransaction(tx1, entries);
    
    // Same ID, different amount
    final tx2 = FinancialTransaction(
      id: 'tx1', type: TransactionType.income, amount: Money(200), date: date, createdAt: date, updatedAt: date,
    );

    expect(
      () => repo.saveTransaction(tx2, entries),
      throwsA(isA<TransactionConflictException>()),
    );
  });

  test('rollback: partial failure leaves no financial state', () async {
    await db.into(db.accounts).insert(AccountsCompanion.insert(
      id: 'acc1', type: AccountType.internal, name: 'Acc 1', createdAt: DateTime.now(), updatedAt: DateTime.now()
    ));

    final date = DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true);
    final tx = FinancialTransaction(
      id: 'tx1', type: TransactionType.income, amount: Money(100), date: date, createdAt: date, updatedAt: date,
    );

    final entries = [
      domain.LedgerEntry(
        id: 'le1', transactionId: 'tx1', accountId: 'acc1', amountMinorUnits: 100, createdAt: date,
      ),
      domain.LedgerEntry(
        id: 'le2', transactionId: 'tx1', accountId: 'INVALID_ACCOUNT', amountMinorUnits: -100, createdAt: date,
      ), // This will fail FK constraint
    ];

    try {
      await repo.saveTransaction(tx, entries);
      fail('Should have thrown an exception');
    } catch (e) {
      // Expected FK constraint exception
    }

    // Verify completely rolled back
    final savedTx = await db.select(db.transactions).get();
    expect(savedTx.isEmpty, true);

    final savedEntries = await db.select(db.ledgerEntries).get();
    expect(savedEntries.isEmpty, true);
  });
}
