import 'package:drift/drift.dart';
import 'accounts.dart';
import 'transactions.dart';

@DataClassName('LedgerEntryEntity')
class LedgerEntries extends Table {
  TextColumn get id => text()();
  
  // When a transaction is deleted, its ledger entries must be cascadingly deleted or soft-deleted.
  // The prompt said: "Be especially careful with cascade behavior... Prefer soft deletion/voiding semantics".
  // For V1, we'll just not cascade delete, or handle it via service. But to maintain integrity, ON DELETE RESTRICT is safest until soft deletes are implemented.
  // We'll use standard references without cascade for now, or just let Drift default (which is no action).
  TextColumn get transactionId => text().references(Transactions, #id)();
  
  // The account this entry affects.
  TextColumn get accountId => text().references(Accounts, #id)();
  
  // Signed integer: positive increases balance, negative decreases balance.
  IntColumn get amountMinorUnits => integer()();
  
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
