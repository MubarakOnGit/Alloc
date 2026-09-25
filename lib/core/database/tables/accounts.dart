import 'package:drift/drift.dart';

enum AccountType { internal, external }

@DataClassName('AccountEntity')
class Accounts extends Table {
  TextColumn get id => text()();
  
  // 0 = internal (mapped to an Alloc category), 1 = external (source/sink)
  IntColumn get type => integer().map(const EnumIndexConverter<AccountType>(AccountType.values))();
  
  TextColumn get name => text()();
  
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
