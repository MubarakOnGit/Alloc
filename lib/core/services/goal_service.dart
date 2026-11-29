import 'dart:async';
import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../database/database.dart';
import '../database/tables/accounts.dart';
import '../domain/goal.dart';
import '../domain/money.dart';
import 'balance_service.dart';

class GoalProgress {
  final Goal goal;
  final int currentBalanceMinorUnits;

  GoalProgress({
    required this.goal,
    required this.currentBalanceMinorUnits,
  });

  double get progressRatio {
    if (goal.targetAmount.minorUnits <= 0) return 0;
    return (currentBalanceMinorUnits / goal.targetAmount.minorUnits).clamp(0.0, 1.0);
  }
}

class GoalService {
  final AppDatabase db;
  final BalanceService balanceService;

  GoalService(this.db, this.balanceService);

  Future<void> createGoal(Goal goal) async {
    if (goal.targetAmount.minorUnits <= 0) {
      throw ArgumentError('Target amount must be strictly positive');
    }

    await db.transaction(() async {
      // Validate basis points invariant
      final existingGoals = await db.select(db.goals).get();
      int totalBp = existingGoals.fold(0, (sum, g) => sum + g.allocationBasisPoints);
      if (totalBp + goal.allocationBasisPoints != 10000) {
        throw ArgumentError('Total goal allocation must equal 100% (10000 basis points)');
      }

      // Create internal account for the goal
      await db.into(db.accounts).insert(
        AccountsCompanion.insert(
          id: goal.accountId,
          type: AccountType.internal,
          name: 'Goal Account (${goal.name})',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        )
      );

      // Insert goal
      await db.into(db.goals).insert(
        GoalsCompanion.insert(
          id: goal.id,
          accountId: goal.accountId,
          name: goal.name,
          allocationBasisPoints: goal.allocationBasisPoints,
          targetAmountMinorUnits: goal.targetAmount.minorUnits,
          deadline: Value(goal.deadline),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        )
      );
    });
  }

  Future<void> saveAllGoals({required List<Goal> toUpdate, required Goal toCreate}) async {
    int totalBp = toUpdate.fold(0, (sum, g) => sum + g.allocationBasisPoints) + toCreate.allocationBasisPoints;
    if (totalBp != 10000) {
      throw ArgumentError('Total goal allocation must equal 100% (10000 basis points)');
    }
    
    if (toCreate.targetAmount.minorUnits <= 0) {
      throw ArgumentError('Target amount must be strictly positive');
    }

    await db.transaction(() async {
      // 1. Update existing
      for (var goal in toUpdate) {
        if (goal.targetAmount.minorUnits <= 0) {
          throw ArgumentError('Target amount must be strictly positive');
        }

        await (db.update(db.goals)..where((g) => g.id.equals(goal.id))).write(
          GoalsCompanion(
            name: Value(goal.name),
            allocationBasisPoints: Value(goal.allocationBasisPoints),
            targetAmountMinorUnits: Value(goal.targetAmount.minorUnits),
            deadline: Value(goal.deadline),
            updatedAt: Value(DateTime.now()),
          )
        );
        
        await (db.update(db.accounts)..where((a) => a.id.equals(goal.accountId))).write(
          AccountsCompanion(
            name: Value('Goal Account (${goal.name})'),
            updatedAt: Value(DateTime.now()),
          )
        );
      }
      
      // 2. Create internal account for new goal
      await db.into(db.accounts).insert(
        AccountsCompanion.insert(
          id: toCreate.accountId,
          type: AccountType.internal,
          name: 'Goal Account (${toCreate.name})',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        )
      );

      // 3. Insert new goal
      await db.into(db.goals).insert(
        GoalsCompanion.insert(
          id: toCreate.id,
          accountId: toCreate.accountId,
          name: toCreate.name,
          allocationBasisPoints: toCreate.allocationBasisPoints,
          targetAmountMinorUnits: toCreate.targetAmount.minorUnits,
          deadline: Value(toCreate.deadline),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        )
      );
    });
  }

  Future<void> updateGoals(List<Goal> updatedGoals) async {
    // A single method to update multiple goals, typically to adjust allocations.
    int totalBp = updatedGoals.fold(0, (sum, g) => sum + g.allocationBasisPoints);
    if (totalBp != 10000 && updatedGoals.isNotEmpty) {
      throw ArgumentError('Total goal allocation must equal 100% (10000 basis points)');
    }

    await db.transaction(() async {
      for (var goal in updatedGoals) {
        if (goal.targetAmount.minorUnits <= 0) {
          throw ArgumentError('Target amount must be strictly positive');
        }

        await (db.update(db.goals)..where((g) => g.id.equals(goal.id))).write(
          GoalsCompanion(
            name: Value(goal.name),
            allocationBasisPoints: Value(goal.allocationBasisPoints),
            targetAmountMinorUnits: Value(goal.targetAmount.minorUnits),
            deadline: Value(goal.deadline),
            updatedAt: Value(DateTime.now()),
          )
        );
        
        // Also update account name if name changed
        await (db.update(db.accounts)..where((a) => a.id.equals(goal.accountId))).write(
          AccountsCompanion(
            name: Value('Goal Account (${goal.name})'),
            updatedAt: Value(DateTime.now()),
          )
        );
      }
    });
  }

  Future<void> deleteGoal(String goalId) async {
    await db.transaction(() async {
      final goal = await (db.select(db.goals)..where((g) => g.id.equals(goalId))).getSingleOrNull();
      if (goal != null) {
        final hasLedger = await _accountHasLedgerHistory(goal.accountId);
        if (hasLedger) {
          throw ArgumentError('Cannot delete a goal with transaction history.');
        }
        await (db.delete(db.goals)..where((g) => g.id.equals(goalId))).go();
        await (db.delete(db.accounts)..where((a) => a.id.equals(goal.accountId))).go();

        // Propagate deletion to Supabase cloud if connected
        try {
          final supabase = Supabase.instance.client;
          if (supabase.auth.currentUser != null) {
            unawaited(supabase.from('goals').delete().eq('id', goalId));
            unawaited(supabase.from('accounts').delete().eq('id', goal.accountId));
          }
        } catch (_) {}
        
        // Validate remaining basis points
        final remainingGoals = await db.select(db.goals).get();
        if (remainingGoals.isNotEmpty) {
          int totalBp = remainingGoals.fold(0, (sum, g) => sum + g.allocationBasisPoints);
          if (totalBp != 10000) {
            throw ArgumentError('Deleting this goal leaves the total allocation at $totalBp. You must adjust other goals first.');
          }
        }
      }
    });
  }

  Future<bool> _accountHasLedgerHistory(String accountId) async {
    final count = await (db.select(db.ledgerEntries)
          ..where((l) => l.accountId.equals(accountId)))
        .get();
    return count.isNotEmpty;
  }
  
  /// Returns a stream of Goals combined with their current category balance.
  /// Uses a single SQL query that watches goals, categories, accounts AND
  /// ledger_entries — so income, expense, and transfer operations immediately
  /// trigger a re-emission with the updated balance.
  Stream<List<GoalProgress>> watchGoalsProgress() {
    final rawSql = '''
      SELECT
        g.id           AS goal_id,
        g.account_id,
        g.name         AS goal_name,
        g.allocation_basis_points,
        g.target_amount_minor_units,
        g.deadline,
        COALESCE(SUM(le.amount_minor_units), 0) AS balance
      FROM goals g
      INNER JOIN accounts  a    ON a.id = g.account_id
      LEFT  JOIN ledger_entries le ON le.account_id = a.id
      GROUP BY g.id, g.account_id, g.name, g.allocation_basis_points, g.target_amount_minor_units, g.deadline
    ''';

    return db.customSelect(
      rawSql,
      readsFrom: {db.goals, db.accounts, db.ledgerEntries},
    ).watch().map((rows) {
      return rows.map((row) {
        return GoalProgress(
          goal: Goal(
            id: row.read<String>('goal_id'),
            accountId: row.read<String>('account_id'),
            name: row.read<String>('goal_name'),
            allocationBasisPoints: row.read<int>('allocation_basis_points'),
            targetAmount: Money(row.read<int>('target_amount_minor_units')),
            deadline: row.readNullable<DateTime>('deadline'),
          ),
          currentBalanceMinorUnits: row.read<int>('balance'),
        );
      }).toList();
    });
  }

  Stream<int> watchUnallocatedGoalBalance() {
    final rawSql = '''
      SELECT COALESCE(SUM(le.amount_minor_units), 0) AS balance
      FROM categories c
      INNER JOIN accounts a ON a.id = c.account_id
      LEFT JOIN ledger_entries le ON le.account_id = a.id
      WHERE c.name = 'Goals'
    ''';
    return db.customSelect(
      rawSql,
      readsFrom: {db.categories, db.accounts, db.ledgerEntries},
    ).watch().map((rows) {
      if (rows.isEmpty) return 0;
      return rows.first.read<int>('balance');
    });
  }

  Future<String?> getGoalsCategoryAccountId() async {
    final cat = await (db.select(db.categories)..where((c) => c.name.equals('Goals'))).getSingleOrNull();
    return cat?.accountId;
  }
}
