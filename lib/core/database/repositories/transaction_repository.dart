import 'package:drift/drift.dart';
import '../../domain/transaction.dart';
import '../../domain/ledger_entry.dart' as domain;
import '../database.dart';

class TransactionConflictException implements Exception {
  final String message;
  TransactionConflictException(this.message);
  @override
  String toString() => 'TransactionConflictException: $message';
}

class TransactionRepository {
  final AppDatabase db;

  TransactionRepository(this.db);

  /// Saves a transaction and its ledger entries atomically.
  /// Enforces idempotency based on transaction ID.
  Future<void> saveTransaction(
    FinancialTransaction tx, 
    List<domain.LedgerEntry> entries,
  ) async {
    await db.transaction(() async {
      // 1. Check for existing transaction
      final existingTx = await (db.select(db.transactions)
            ..where((t) => t.id.equals(tx.id)))
          .getSingleOrNull();

      if (existingTx != null) {
        // Compare financially meaningful payload to ensure idempotency.
        // Drift stores datetimes as seconds since epoch, causing precision loss for milliseconds.
        final existingSeconds = existingTx.date.millisecondsSinceEpoch ~/ 1000;
        final txSeconds = tx.date.millisecondsSinceEpoch ~/ 1000;
        
        if (existingTx.type == tx.type && 
            existingTx.amountMinorUnits == tx.amount.minorUnits &&
            existingSeconds == txSeconds &&
            existingTx.title == tx.title) {
          // Idempotent retry. Do nothing.
          return;
        } else {
          throw TransactionConflictException(
            'Transaction ID ${tx.id} already exists with conflicting payload.',
          );
        }
      }

      // 2. Insert transaction
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          id: tx.id,
          type: tx.type,
          amountMinorUnits: tx.amount.minorUnits,
          date: tx.date,
          title: Value(tx.title),
          createdAt: tx.createdAt,
          updatedAt: tx.updatedAt,
        ),
      );

      // 3. Insert ledger entries
      for (final entry in entries) {
        await db.into(db.ledgerEntries).insert(
          LedgerEntriesCompanion.insert(
            id: entry.id,
            transactionId: entry.transactionId,
            accountId: entry.accountId,
            amountMinorUnits: entry.amountMinorUnits,
            createdAt: entry.createdAt,
          ),
        );
      }
    });
  }

  /// Returns a stream of all transactions joined with their ledger entries,
  /// accounts, categories, and goals to enable efficient name resolution.
  /// Used exclusively by the read-only transaction history feature.
  Stream<List<QueryRow>> watchTransactionHistoryData() {
    final query = '''
      SELECT 
        t.id AS tx_id, 
        t.type AS tx_type, 
        t.amount_minor_units AS tx_amount, 
        t.date AS tx_date, 
        t.title AS tx_title, 
        t.created_at AS tx_created_at,
        le.amount_minor_units AS le_amount,
        a.id AS acc_id, 
        a.type AS acc_type, 
        a.name AS acc_name,
        c.name AS cat_name,
        g.name AS goal_name
      FROM transactions t
      INNER JOIN ledger_entries le ON le.transaction_id = t.id
      INNER JOIN accounts a ON a.id = le.account_id
      LEFT JOIN categories c ON c.account_id = a.id
      LEFT JOIN goals g ON g.account_id = a.id
      ORDER BY t.date DESC, t.created_at DESC
    ''';
    
    return db.customSelect(
      query,
      readsFrom: {
        db.transactions,
        db.ledgerEntries,
        db.accounts,
        db.categories,
        db.goals,
      },
    ).watch();
  }
}
