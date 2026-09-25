import 'package:drift/drift.dart';
import '../../domain/transaction.dart';

@DataClassName('TransactionEntity')
class Transactions extends Table {
  TextColumn get id => text()();
  
  // 0=income, 1=expense, 2=transfer
  IntColumn get type => integer().map(const EnumIndexConverter<TransactionType>(TransactionType.values))();
  
  // Must be strictly positive at the DB level via CHECK constraint (done in schema setup/checks if needed, or just domain).
  // Drift check constraint:
  IntColumn get amountMinorUnits => integer().check(amountMinorUnits.isBiggerThan(const Constant(0)))();
  
  DateTimeColumn get date => dateTime()();
  TextColumn get title => text().nullable()();
  
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
