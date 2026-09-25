import 'package:drift/drift.dart';
import 'accounts.dart';

@DataClassName('CategoryEntity')
class Categories extends Table {
  TextColumn get id => text()();
  
  // Spendable categories have exactly one internal account. Container categories have null.
  TextColumn get accountId => text().nullable().references(Accounts, #id)();
  
  // Hierarchical parent
  TextColumn get parentId => text().nullable().references(Categories, #id)();
  
  TextColumn get name => text()();
  
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
  
  // An internal account should not be assigned to multiple categories.
  @override
  List<Set<Column>> get uniqueKeys => [{accountId}];
}
