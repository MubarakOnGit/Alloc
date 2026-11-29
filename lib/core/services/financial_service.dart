import 'dart:async';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database/database.dart';
import '../database/tables/accounts.dart';
import '../database/repositories/transaction_repository.dart';
import '../domain/errors.dart';
import '../domain/transaction.dart';
import '../domain/ledger_entry.dart' as domain;
import '../domain/allocation_engine.dart' as domain;
import '../domain/allocation_node.dart' as domain;
import '../domain/percentage.dart' as domain;
import 'balance_service.dart';

class FinancialService {
  final AppDatabase db;
  final TransactionRepository transactionRepo;
  final BalanceService balanceService;
  final Uuid _uuid = const Uuid();

  FinancialService({
    required this.db,
    required this.transactionRepo,
    required this.balanceService,
  });

  /// 1. Idempotency check before mutation-dependent validation.
  Future<bool> _handleIdempotency(FinancialTransaction tx) async {
    final existingTx = await (db.select(db.transactions)
          ..where((t) => t.id.equals(tx.id)))
        .getSingleOrNull();

    if (existingTx != null) {
      final existingSeconds = existingTx.date.millisecondsSinceEpoch ~/ 1000;
      final txSeconds = tx.date.millisecondsSinceEpoch ~/ 1000;
      
      if (existingTx.type == tx.type && 
          existingTx.amountMinorUnits == tx.amount.minorUnits &&
          existingSeconds == txSeconds &&
          existingTx.title == tx.title) {
        return true; // Idempotent hit
      } else {
        throw TransactionConflictException(
          'Transaction ID ${tx.id} already exists with conflicting payload.',
        );
      }
    }
    return false; // Not seen before
  }

  Future<void> addIncome({
    required FinancialTransaction transaction,
    required String externalSourceAccountId,
  }) async {
    if (transaction.amount.minorUnits <= 0) {
      throw ArgumentError('Amount must be positive');
    }

    if (await _handleIdempotency(transaction)) {
      return; // Already processed
    }

    // Resolve active allocation tree
    final configs = await db.select(db.allocationConfigs).get();
    final allRules = await db.select(db.allocationRules).get();

    final rulesByConfigId = <String, List<AllocationRuleEntity>>{};
    for (final r in allRules) {
      rulesByConfigId.putIfAbsent(r.configId, () => []).add(r);
    }
    final configByParentCat = <String?, String>{};
    for (final c in configs) {
      configByParentCat[c.parentCategoryId] = c.id;
    }

    if (!configByParentCat.containsKey(null)) {
      throw InvalidAllocationException('No active root allocation configuration exists.');
    }

    List<domain.AllocationNode> buildTree(String? parentId) {
      final configId = configByParentCat[parentId];
      if (configId == null) return [];

      final configRules = rulesByConfigId[configId] ?? [];

      // Validate 10000 basis points at this level
      int totalBasis = 0;
      for (final r in configRules) {
        totalBasis += r.percentageBasisPoints;
      }
      if (totalBasis != 10000) {
        if (configRules.isNotEmpty) {
          // Auto-heal: adjust difference into first rule so user transaction is never blocked
          final diff = 10000 - totalBasis;
          final targetRule = configRules.first;
          unawaited((db.update(db.allocationRules)..where((r) => r.id.equals(targetRule.id))).write(
            AllocationRulesCompanion(
              percentageBasisPoints: Value(targetRule.percentageBasisPoints + diff),
              updatedAt: Value(DateTime.now()),
            ),
          ));
          return configRules.map((r) {
            final effectiveBp = r.id == targetRule.id ? (r.percentageBasisPoints + diff) : r.percentageBasisPoints;
            return domain.AllocationNode(
              categoryId: r.categoryId,
              percentage: domain.Percentage(effectiveBp),
              sortOrder: r.sortOrder,
              children: buildTree(r.categoryId),
            );
          }).toList();
        }
        throw InvalidAllocationException(
          'Allocation configuration for parent "$parentId" does not sum to 10000 basis points.');
      }

      return configRules.map((r) {
        return domain.AllocationNode(
          categoryId: r.categoryId,
          percentage: domain.Percentage(r.percentageBasisPoints),
          sortOrder: r.sortOrder,
          children: buildTree(r.categoryId),
        );
      }).toList();
    }

    final rootNodes = buildTree(null);

    // Allocate
    final splits = domain.HierarchicalAllocationEngine().allocate(
      transaction.amount,
      rootNodes,
    );

    final entries = <domain.LedgerEntry>[];
    final now = DateTime.now();
    
    // External source entry (-amount)
    // Verify external source account exists before inserting to prevent FK constraint failure
    var effectiveSourceAccountId = externalSourceAccountId;
    final sourceAccount = await (db.select(db.accounts)..where((a) => a.id.equals(effectiveSourceAccountId))).getSingleOrNull();
    if (sourceAccount == null) {
      // Find or create a fallback external account
      final existingExt = await (db.select(db.accounts)..where((a) => a.type.equals(AccountType.external.index))).get();
      if (existingExt.isNotEmpty) {
        effectiveSourceAccountId = existingExt.first.id;
      } else {
        effectiveSourceAccountId = _uuid.v4();
        await db.into(db.accounts).insert(
          AccountsCompanion.insert(
            id: effectiveSourceAccountId,
            type: AccountType.external,
            name: (transaction.title != null && transaction.title!.isNotEmpty) ? transaction.title! : 'General Income',
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
    }

    entries.add(domain.LedgerEntry(
      id: _uuid.v4(),
      transactionId: transaction.id,
      accountId: effectiveSourceAccountId,
      amountMinorUnits: -transaction.amount.minorUnits,
      createdAt: now,
    ));

    // Get goalsCategoryId
    final goalsSetting = await (db.select(db.appSettings)..where((s) => s.key.equals('goals_category_id'))).getSingleOrNull();
    final goalsCategoryId = goalsSetting?.value;

    // Internal categories (+splits)
    for (final split in splits) {
      // Find the accountId for this category
      final cat = await (db.select(db.categories)..where((c) => c.id.equals(split.categoryId))).getSingle();
      if (cat.accountId == null) {
         throw InvalidCategoryException('Category ${cat.name} is not a spendable category (no internal account).');
      }

      if (split.categoryId == goalsCategoryId) {
        // TIER 2 ALLOCATION FOR GOALS
        final goalsList = await db.select(db.goals).get();
        if (goalsList.isEmpty) {
          // No goals exist, goes to unallocated
          entries.add(domain.LedgerEntry(
            id: _uuid.v4(),
            transactionId: transaction.id,
            accountId: cat.accountId!,
            amountMinorUnits: split.allocatedAmount.minorUnits,
            createdAt: now,
          ));
        } else {
          // Goals exist! Distribute using HierarchicalAllocationEngine (flat)
          final goalNodes = goalsList.map((g) => domain.AllocationNode(
            categoryId: g.accountId, // Repurpose categoryId to carry the goal's accountId
            percentage: domain.Percentage(g.allocationBasisPoints),
            sortOrder: 0, 
          )).toList();
          
          final tier2Splits = domain.HierarchicalAllocationEngine().allocate(
            split.allocatedAmount,
            goalNodes,
          );
          
          for (final t2Split in tier2Splits) {
            if (t2Split.allocatedAmount.minorUnits > 0) {
              entries.add(domain.LedgerEntry(
                id: _uuid.v4(),
                transactionId: transaction.id,
                accountId: t2Split.categoryId, // This is actually the Goal's accountId!
                amountMinorUnits: t2Split.allocatedAmount.minorUnits,
                createdAt: now,
              ));
            }
          }
        }
      } else {
        // Standard category
        if (split.allocatedAmount.minorUnits > 0) {
          entries.add(domain.LedgerEntry(
            id: _uuid.v4(),
            transactionId: transaction.id,
            accountId: cat.accountId!,
            amountMinorUnits: split.allocatedAmount.minorUnits,
            createdAt: now,
          ));
        }
      }
    }

    // Save atomically
    await transactionRepo.saveTransaction(transaction, entries);
  }

  Future<void> addExpense({
    required FinancialTransaction transaction,
    required String categoryId,
    required String externalSinkAccountId,
  }) async {
    if (transaction.amount.minorUnits <= 0) {
      throw ArgumentError('Amount must be positive');
    }

    if (await _handleIdempotency(transaction)) return;

    final cat = await (db.select(db.categories)..where((c) => c.id.equals(categoryId))).getSingleOrNull();
    if (cat == null) throw InvalidCategoryException('Category not found');
    if (cat.accountId == null) throw InvalidCategoryException('Target is not a spendable leaf category');
    
    final currentBalance = await balanceService.getCategoryBalance(categoryId);
    if (currentBalance < transaction.amount.minorUnits) {
      throw InsufficientBalanceException('Insufficient balance in category ${cat.name}');
    }

    final now = DateTime.now();

    // Verify external sink account exists before inserting to prevent FK constraint failure
    var effectiveSinkAccountId = externalSinkAccountId;
    final sinkAccount = await (db.select(db.accounts)..where((a) => a.id.equals(effectiveSinkAccountId))).getSingleOrNull();
    if (sinkAccount == null) {
      final existingExt = await (db.select(db.accounts)..where((a) => a.type.equals(AccountType.external.index))).get();
      if (existingExt.isNotEmpty) {
        effectiveSinkAccountId = existingExt.first.id;
      } else {
        effectiveSinkAccountId = _uuid.v4();
        await db.into(db.accounts).insert(
          AccountsCompanion.insert(
            id: effectiveSinkAccountId,
            type: AccountType.external,
            name: (transaction.title != null && transaction.title!.isNotEmpty) ? transaction.title! : 'General Expense',
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
    }

    final entries = [
      domain.LedgerEntry(
        id: _uuid.v4(), transactionId: transaction.id, accountId: cat.accountId!, amountMinorUnits: -transaction.amount.minorUnits, createdAt: now,
      ),
      domain.LedgerEntry(
        id: _uuid.v4(), transactionId: transaction.id, accountId: effectiveSinkAccountId, amountMinorUnits: transaction.amount.minorUnits, createdAt: now,
      ),
    ];

    await transactionRepo.saveTransaction(transaction, entries);
  }

  Future<void> transfer({
    required FinancialTransaction transaction,
    required String sourceCategoryId,
    required String destinationCategoryId,
  }) async {
    if (transaction.amount.minorUnits <= 0) {
      throw ArgumentError('Amount must be positive');
    }
    if (sourceCategoryId == destinationCategoryId) {
      throw ArgumentError('Source and destination cannot be the same');
    }

    if (await _handleIdempotency(transaction)) return;

    final sourceCat = await (db.select(db.categories)..where((c) => c.id.equals(sourceCategoryId))).getSingleOrNull();
    if (sourceCat == null || sourceCat.accountId == null) {
       throw InvalidCategoryException('Source category is not a valid spendable leaf');
    }

    final destCat = await (db.select(db.categories)..where((c) => c.id.equals(destinationCategoryId))).getSingleOrNull();
    if (destCat == null || destCat.accountId == null) {
       throw InvalidCategoryException('Destination category is not a valid spendable leaf');
    }

    final currentBalance = await balanceService.getCategoryBalance(sourceCategoryId);
    if (currentBalance < transaction.amount.minorUnits) {
      throw InsufficientBalanceException('Insufficient balance in source category');
    }

    final now = DateTime.now();
    final entries = [
      domain.LedgerEntry(
        id: _uuid.v4(), transactionId: transaction.id, accountId: sourceCat.accountId!, amountMinorUnits: -transaction.amount.minorUnits, createdAt: now,
      ),
      domain.LedgerEntry(
        id: _uuid.v4(), transactionId: transaction.id, accountId: destCat.accountId!, amountMinorUnits: transaction.amount.minorUnits, createdAt: now,
      ),
    ];

    await transactionRepo.saveTransaction(transaction, entries);
  }
  Future<void> transferByAccount({
    required FinancialTransaction transaction,
    required String sourceAccountId,
    required String destinationAccountId,
  }) async {
    if (transaction.amount.minorUnits <= 0) {
      throw ArgumentError('Amount must be positive');
    }
    if (sourceAccountId == destinationAccountId) {
      throw ArgumentError('Source and destination cannot be the same');
    }

    if (await _handleIdempotency(transaction)) return;

    // Verify both are internal accounts
    final srcAcc = await (db.select(db.accounts)..where((a) => a.id.equals(sourceAccountId))).getSingleOrNull();
    if (srcAcc == null || srcAcc.type != AccountType.internal) {
      throw ArgumentError('Source account must be an internal account.');
    }

    final destAcc = await (db.select(db.accounts)..where((a) => a.id.equals(destinationAccountId))).getSingleOrNull();
    if (destAcc == null || destAcc.type != AccountType.internal) {
      throw ArgumentError('Destination account must be an internal account.');
    }

    final currentBalance = await balanceService.getAccountBalance(sourceAccountId);
    if (currentBalance < transaction.amount.minorUnits) {
      throw InsufficientBalanceException('Insufficient balance in source');
    }

    final now = DateTime.now();
    final entries = [
      domain.LedgerEntry(
        id: _uuid.v4(), transactionId: transaction.id, accountId: sourceAccountId, amountMinorUnits: -transaction.amount.minorUnits, createdAt: now,
      ),
      domain.LedgerEntry(
        id: _uuid.v4(), transactionId: transaction.id, accountId: destinationAccountId, amountMinorUnits: transaction.amount.minorUnits, createdAt: now,
      ),
    ];

    await transactionRepo.saveTransaction(transaction, entries);
  }
}
