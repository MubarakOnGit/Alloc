import 'dart:io';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import 'tables/accounts.dart';
import 'tables/app_settings.dart';
import 'tables/categories.dart';
import 'tables/transactions.dart';
import 'tables/ledger_entries.dart';
import 'tables/goals.dart';
import 'tables/allocation_configs.dart';
import 'tables/allocation_rules.dart';
import '../domain/transaction.dart';

part 'database.g.dart';

@DriftDatabase(tables: [
  AppSettings,
  Accounts,
  Categories,
  Transactions,
  LedgerEntries,
  Goals,
  AllocationConfigs,
  AllocationRules,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());
  AppDatabase.forTesting(DatabaseConnection connection) : super(connection);

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 2) {
          await m.createTable(appSettings);
        }
        if (from < 3) {
          // Check for duplicate category IDs first to ensure safe migration
          final hasDuplicates = await customSelect(
            'SELECT category_id, COUNT(*) as c FROM goals GROUP BY category_id HAVING c > 1 LIMIT 1'
          ).get();
          
          if (hasDuplicates.isEmpty) {
            await m.issueCustomQuery('CREATE UNIQUE INDEX IF NOT EXISTS idx_goals_category_id ON goals (category_id);');
          }
        }
        if (from < 4) {
          // v3 to v4 migration:
          // 1. Drop existing goals table (after backing up if necessary)
          // Wait, SQLite doesn't easily let us drop columns. 
          // We must create a temporary table, or use drift's TableMigration.
          // Since we need to assign a new Account to each Goal, we'll do it manually.
          
          final existingGoals = await customSelect('SELECT * FROM goals').get();
          
          await m.issueCustomQuery('DROP INDEX IF EXISTS idx_goals_category_id;');
          await m.issueCustomQuery('DROP TABLE goals;');
          
          await m.createTable(goals);
          
          final now = DateTime.now();
          final uuid = const Uuid();
          
          // Distribute 10000 basis points evenly among existing goals
          final goalCount = existingGoals.length;
          int remainingBp = 10000;
          final basisPointsPerGoal = goalCount > 0 ? 10000 ~/ goalCount : 0;
          
          for (var i = 0; i < existingGoals.length; i++) {
            final row = existingGoals[i];
            final goalId = row.read<String>('id');
            final categoryId = row.read<String>('category_id');
            final targetAmount = row.read<int>('target_amount_minor_units');
            final deadlineStr = row.read<String?>('deadline');
            
            // Get category name for the goal name
            final categoryNameRows = await customSelect('SELECT name FROM categories WHERE id = ?', variables: [Variable.withString(categoryId)]).get();
            final goalName = categoryNameRows.isNotEmpty ? categoryNameRows.first.read<String>('name') : 'Unnamed Goal';
            
            // Give the last goal the remaining basis points to ensure exact 10000
            final bp = (i == existingGoals.length - 1) ? remainingBp : basisPointsPerGoal;
            remainingBp -= bp;
            
            // Create a new internal account for this goal (starts at 0 balance)
            final newAccountId = uuid.v4();
            await into(accounts).insert(AccountsCompanion.insert(
              id: newAccountId,
              type: AccountType.internal,
              name: 'Goal Account (Migrated)',
              createdAt: now,
              updatedAt: now,
            ));
            
            // Insert into the new goals table
            await into(goals).insert(GoalsCompanion.insert(
              id: goalId,
              accountId: newAccountId,
              name: goalName,
              allocationBasisPoints: bp,
              targetAmountMinorUnits: targetAmount,
              deadline: Value(deadlineStr != null ? DateTime.parse(deadlineStr) : null),
              createdAt: now,
              updatedAt: now,
            ));
          }
        }
        if (from < 5) {
          // v5 originally added `is_archived`. We no longer want it.
          // For fresh migrations from <5, we do nothing.
        }
        if (from < 6) {
          // Drop `is_archived` if it was added in a previous v5 migration.
          try {
            await m.issueCustomQuery('ALTER TABLE categories DROP COLUMN is_archived;');
          } catch (_) {
            // Ignore if column doesn't exist or SQLite < 3.35 doesn't support DROP COLUMN.
          }
        }
      },
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
      },
    );
  }
  /// Deletes every row from every table, resetting the app to a fresh state.
  Future<void> wipeAllData() async {
    // Temporarily disable foreign key enforcement so we can delete in any order.
    await customStatement('PRAGMA foreign_keys = OFF');
    try {
      await transaction(() async {
        await delete(ledgerEntries).go();
        await delete(transactions).go();
        await delete(allocationRules).go();
        await delete(allocationConfigs).go();
        await delete(goals).go();
        await delete(accounts).go();
        await delete(categories).go();
        await delete(appSettings).go();
      });
    } finally {
      // Always re-enable FK enforcement, even if the wipe fails.
      await customStatement('PRAGMA foreign_keys = ON');
    }
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'alloc_db.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
