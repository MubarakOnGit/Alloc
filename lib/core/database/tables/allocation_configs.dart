import 'package:drift/drift.dart';
import 'categories.dart';

@DataClassName('AllocationConfigEntity')
class AllocationConfigs extends Table {
  TextColumn get id => text()();
  
  // Null means it's a root-level allocation configuration.
  // Otherwise, it applies to this parent category's children.
  TextColumn get parentCategoryId => text().nullable().references(Categories, #id)();
  
  TextColumn get name => text()();
  
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
