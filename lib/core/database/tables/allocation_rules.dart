import 'package:drift/drift.dart';
import 'allocation_configs.dart';
import 'categories.dart';

@DataClassName('AllocationRuleEntity')
class AllocationRules extends Table {
  TextColumn get id => text()();
  
  TextColumn get configId => text().references(AllocationConfigs, #id)();
  
  // The category this rule allocates to.
  TextColumn get categoryId => text().references(Categories, #id)();
  
  // Percentage in basis points (0-10000)
  IntColumn get percentageBasisPoints => integer().check(percentageBasisPoints.isBetweenValues(0, 10000))();
  
  IntColumn get sortOrder => integer()();
  
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
  
  // A category can only appear once per config
  @override
  List<Set<Column>> get uniqueKeys => [{configId, categoryId}];
}
