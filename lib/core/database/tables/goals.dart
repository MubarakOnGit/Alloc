import 'package:drift/drift.dart';
import 'accounts.dart';

@DataClassName('GoalEntity')
class Goals extends Table {
  TextColumn get id => text()();
  
  // Name of the goal
  TextColumn get name => text()();
  
  // A goal gets its own internal account
  TextColumn get accountId => text().references(Accounts, #id).unique()();
  
  // Percentage allocation of the "Goals" slice of income
  IntColumn get allocationBasisPoints => integer()();
  
  // Target amount in minor units
  IntColumn get targetAmountMinorUnits => integer()();
  
  DateTimeColumn get deadline => dateTime().nullable()();
  
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
