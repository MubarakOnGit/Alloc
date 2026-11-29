import 'dart:async';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/database.dart';
import '../database/tables/accounts.dart';
import '../domain/transaction.dart';

enum SyncStatus { idle, syncing, success, error }

class SyncResult {
  final bool success;
  final String? errorMessage;
  final int uploadedCount;
  final int downloadedCount;

  const SyncResult({
    required this.success,
    this.errorMessage,
    this.uploadedCount = 0,
    this.downloadedCount = 0,
  });
}

class SyncService {
  final AppDatabase db;
  final SupabaseClient supabase;

  bool _isSyncing = false;
  DateTime? _lastSyncedAt;

  SyncService({
    required this.db,
    required this.supabase,
  });

  DateTime? get lastSyncedAt => _lastSyncedAt;
  bool get isSyncing => _isSyncing;

  /// Performs a full bidirectional delta-sync between local Drift and Supabase.
  Future<SyncResult> sync() async {
    final user = supabase.auth.currentUser;
    if (user == null) {
      return const SyncResult(
        success: false,
        errorMessage: 'User is not authenticated. Please log in to sync.',
      );
    }

    if (_isSyncing) {
      return const SyncResult(success: true);
    }

    _isSyncing = true;

    try {
      return await _performSync(user).timeout(
        const Duration(seconds: 25),
        onTimeout: () {
          return const SyncResult(
            success: false,
            errorMessage:
                'Connection timed out. Your changes are saved locally and will sync once reconnected.',
          );
        },
      );
    } catch (e, st) {
      debugPrint('SyncService error: $e\n$st');
      return SyncResult(
        success: false,
        errorMessage: _formatSyncError(e),
      );
    } finally {
      _isSyncing = false;
    }
  }

  Future<SyncResult> _performSync(User user) async {
    int uploaded = 0;
    int downloaded = 0;

    // 1. Retrieve last sync timestamp from local settings
    final lastSyncSetting = await (db.select(db.appSettings)
          ..where((s) => s.key.equals('supabase_last_synced_at')))
        .getSingleOrNull();

    DateTime? lastSyncTime;
    if (lastSyncSetting != null && lastSyncSetting.value.isNotEmpty) {
      lastSyncTime = DateTime.tryParse(lastSyncSetting.value);
    }

    final syncStartTime = DateTime.now().toUtc();

    // Check if this is the first sync on this device for this login session.
    bool skipLocalPush = false;
    if (lastSyncTime == null) {
      try {
        final remoteExistingAccounts = await supabase
            .from('accounts')
            .select('id')
            .eq('user_id', user.id)
            .limit(1);

        final cloudHasData = (remoteExistingAccounts as List).isNotEmpty;
        if (cloudHasData) {
          // CLOUD IS SOURCE OF TRUTH:
          // The user logged into an existing account that already has cloud data.
          // Wipe local temporary/starter data so it does not collide or duplicate.
          await db.wipeAllData();
          skipLocalPush = true;
        }
      } catch (e) {
        debugPrint('SyncService: Error checking existing remote data: $e');
      }
    }

    // ─── STEP 1: PUSH LOCAL MUTATIONS TO SUPABASE ─────────────────────────
    // We push in topological foreign-key order:
    // Accounts -> Categories -> AllocationConfigs -> AllocationRules -> Goals -> Transactions -> LedgerEntries -> Settings
    if (!skipLocalPush) {
      // Accounts
      final localAccounts = await db.select(db.accounts).get();
      final accountsToPush = lastSyncTime == null
          ? localAccounts
          : localAccounts.where((a) => a.updatedAt.isAfter(lastSyncTime!)).toList();

      if (accountsToPush.isNotEmpty) {
        final payload = accountsToPush.map((a) => {
          'id': a.id,
          'user_id': user.id,
          'type': a.type.index,
          'name': a.name,
          'created_at': a.createdAt.toUtc().toIso8601String(),
          'updated_at': a.updatedAt.toUtc().toIso8601String(),
        }).toList();
        await supabase.from('accounts').upsert(payload);
        uploaded += payload.length;
      }

      // Categories
      final localCategories = await db.select(db.categories).get();
      final categoriesToPush = lastSyncTime == null
          ? localCategories
          : localCategories.where((c) => c.updatedAt.isAfter(lastSyncTime!)).toList();

      if (categoriesToPush.isNotEmpty) {
        final payload = categoriesToPush.map((c) => {
          'id': c.id,
          'user_id': user.id,
          'account_id': c.accountId,
          'parent_id': c.parentId,
          'name': c.name,
          'created_at': c.createdAt.toUtc().toIso8601String(),
          'updated_at': c.updatedAt.toUtc().toIso8601String(),
        }).toList();
        await supabase.from('categories').upsert(payload);
        uploaded += payload.length;
      }

      // Allocation Configs
      final localConfigs = await db.select(db.allocationConfigs).get();
      final configsToPush = lastSyncTime == null
          ? localConfigs
          : localConfigs.where((c) => c.updatedAt.isAfter(lastSyncTime!)).toList();

      if (configsToPush.isNotEmpty) {
        final payload = configsToPush.map((c) => {
          'id': c.id,
          'user_id': user.id,
          'parent_category_id': c.parentCategoryId,
          'name': c.name,
          'created_at': c.createdAt.toUtc().toIso8601String(),
          'updated_at': c.updatedAt.toUtc().toIso8601String(),
        }).toList();
        await supabase.from('allocation_configs').upsert(payload);
        uploaded += payload.length;
      }

      // Allocation Rules
      final localRules = await db.select(db.allocationRules).get();
      final rulesToPush = lastSyncTime == null
          ? localRules
          : localRules.where((r) => r.updatedAt.isAfter(lastSyncTime!)).toList();

      if (rulesToPush.isNotEmpty) {
        final payload = rulesToPush.map((r) => {
          'id': r.id,
          'user_id': user.id,
          'config_id': r.configId,
          'category_id': r.categoryId,
          'percentage_basis_points': r.percentageBasisPoints,
          'sort_order': r.sortOrder,
          'created_at': r.createdAt.toUtc().toIso8601String(),
          'updated_at': r.updatedAt.toUtc().toIso8601String(),
        }).toList();
        await supabase.from('allocation_rules').upsert(payload);
        uploaded += payload.length;
      }

      // Goals
      final localGoals = await db.select(db.goals).get();
      final goalsToPush = lastSyncTime == null
          ? localGoals
          : localGoals.where((g) => g.updatedAt.isAfter(lastSyncTime!)).toList();

      if (goalsToPush.isNotEmpty) {
        final payload = goalsToPush.map((g) => {
          'id': g.id,
          'user_id': user.id,
          'account_id': g.accountId,
          'name': g.name,
          'allocation_basis_points': g.allocationBasisPoints,
          'target_amount_minor_units': g.targetAmountMinorUnits,
          'deadline': g.deadline?.toUtc().toIso8601String(),
          'created_at': g.createdAt.toUtc().toIso8601String(),
          'updated_at': g.updatedAt.toUtc().toIso8601String(),
        }).toList();
        await supabase.from('goals').upsert(payload);
        uploaded += payload.length;
      }

      // Transactions
      final localTransactions = await db.select(db.transactions).get();
      final transactionsToPush = lastSyncTime == null
          ? localTransactions
          : localTransactions.where((t) => t.updatedAt.isAfter(lastSyncTime!)).toList();

      if (transactionsToPush.isNotEmpty) {
        final payload = transactionsToPush.map((t) => {
          'id': t.id,
          'user_id': user.id,
          'type': t.type.index,
          'amount_minor_units': t.amountMinorUnits,
          'date': t.date.toUtc().toIso8601String(),
          'title': t.title,
          'created_at': t.createdAt.toUtc().toIso8601String(),
          'updated_at': t.updatedAt.toUtc().toIso8601String(),
        }).toList();
        await supabase.from('transactions').upsert(payload);
        uploaded += payload.length;
      }

      // Ledger Entries
      final localEntries = await db.select(db.ledgerEntries).get();
      final entriesToPush = lastSyncTime == null
          ? localEntries
          : localEntries.where((le) => le.createdAt.isAfter(lastSyncTime!)).toList();

      if (entriesToPush.isNotEmpty) {
        final payload = entriesToPush.map((le) => {
          'id': le.id,
          'user_id': user.id,
          'transaction_id': le.transactionId,
          'account_id': le.accountId,
          'amount_minor_units': le.amountMinorUnits,
          'created_at': le.createdAt.toUtc().toIso8601String(),
          'updated_at': le.createdAt.toUtc().toIso8601String(),
        }).toList();
        await supabase.from('ledger_entries').upsert(payload);
        uploaded += payload.length;
      }

      // App Settings
      final localSettings = await db.select(db.appSettings).get();
      final settingsToPush = localSettings
          .where((s) => s.key != 'supabase_last_synced_at')
          .map((s) => {
                'user_id': user.id,
                'key': s.key,
                'value': s.value,
                'updated_at': syncStartTime.toIso8601String(),
              })
          .toList();

      if (settingsToPush.isNotEmpty) {
        await supabase.from('app_settings').upsert(settingsToPush);
      }
    }

    // ─── STEP 2: PULL REMOTE MUTATIONS FROM SUPABASE ───────────────────────
    // Accounts
    var accountsQuery = supabase.from('accounts').select();
    if (lastSyncTime != null) {
      accountsQuery = accountsQuery.gt('updated_at', lastSyncTime.toIso8601String());
    }
    final remoteAccounts = await accountsQuery.limit(10000);

    // Categories
    var categoriesQuery = supabase.from('categories').select();
    if (lastSyncTime != null) {
      categoriesQuery = categoriesQuery.gt('updated_at', lastSyncTime.toIso8601String());
    }
    final remoteCategories = await categoriesQuery.limit(10000);

    // Allocation Configs
    var configsQuery = supabase.from('allocation_configs').select();
    if (lastSyncTime != null) {
      configsQuery = configsQuery.gt('updated_at', lastSyncTime.toIso8601String());
    }
    final remoteConfigs = await configsQuery.limit(10000);

    // Allocation Rules
    var rulesQuery = supabase.from('allocation_rules').select();
    if (lastSyncTime != null) {
      rulesQuery = rulesQuery.gt('updated_at', lastSyncTime.toIso8601String());
    }
    final remoteRules = await rulesQuery.limit(10000);

    // Goals
    var goalsQuery = supabase.from('goals').select();
    if (lastSyncTime != null) {
      goalsQuery = goalsQuery.gt('updated_at', lastSyncTime.toIso8601String());
    }
    final remoteGoals = await goalsQuery.limit(10000);

    // Transactions
    var txQuery = supabase.from('transactions').select();
    if (lastSyncTime != null) {
      txQuery = txQuery.gt('updated_at', lastSyncTime.toIso8601String());
    }
    final remoteTransactions = await txQuery.limit(10000);

    // Ledger Entries
    var leQuery = supabase.from('ledger_entries').select();
    if (lastSyncTime != null) {
      leQuery = leQuery.gt('updated_at', lastSyncTime.toIso8601String());
    }
    final remoteEntries = await leQuery.limit(10000);

    // App Settings
    var settingsQuery = supabase.from('app_settings').select();
    if (lastSyncTime != null) {
      settingsQuery = settingsQuery.gt('updated_at', lastSyncTime.toIso8601String());
    }
    final remoteSettings = await settingsQuery.limit(10000);

    // ─── SAFE LOCAL INSERTION (PRAGMA foreign_keys = OFF) ─────────────────
    // Protect against arbitrary arrival order and circular foreign key constraints
    await db.customStatement('PRAGMA foreign_keys = OFF');
    try {
      await db.transaction(() async {
        for (final raw in (remoteAccounts as List)) {
          await db.into(db.accounts).insertOnConflictUpdate(AccountsCompanion(
            id: Value(raw['id'] as String),
            type: Value(AccountType.values[raw['type'] as int]),
            name: Value(raw['name'] as String),
            createdAt: Value(DateTime.parse(raw['created_at'] as String)),
            updatedAt: Value(DateTime.parse(raw['updated_at'] as String)),
          ));
          downloaded++;
        }

        for (final raw in (remoteCategories as List)) {
          await db.into(db.categories).insertOnConflictUpdate(CategoriesCompanion(
            id: Value(raw['id'] as String),
            accountId: Value(raw['account_id'] as String?),
            parentId: Value(raw['parent_id'] as String?),
            name: Value(raw['name'] as String),
            createdAt: Value(DateTime.parse(raw['created_at'] as String)),
            updatedAt: Value(DateTime.parse(raw['updated_at'] as String)),
          ));
          downloaded++;
        }

        for (final raw in (remoteConfigs as List)) {
          await db.into(db.allocationConfigs).insertOnConflictUpdate(AllocationConfigsCompanion(
            id: Value(raw['id'] as String),
            parentCategoryId: Value(raw['parent_category_id'] as String?),
            name: Value(raw['name'] as String),
            createdAt: Value(DateTime.parse(raw['created_at'] as String)),
            updatedAt: Value(DateTime.parse(raw['updated_at'] as String)),
          ));
          downloaded++;
        }

        for (final raw in (remoteRules as List)) {
          await db.into(db.allocationRules).insertOnConflictUpdate(AllocationRulesCompanion(
            id: Value(raw['id'] as String),
            configId: Value(raw['config_id'] as String),
            categoryId: Value(raw['category_id'] as String),
            percentageBasisPoints: Value(raw['percentage_basis_points'] as int),
            sortOrder: Value(raw['sort_order'] as int),
            createdAt: Value(DateTime.parse(raw['created_at'] as String)),
            updatedAt: Value(DateTime.parse(raw['updated_at'] as String)),
          ));
          downloaded++;
        }

        for (final raw in (remoteGoals as List)) {
          await db.into(db.goals).insertOnConflictUpdate(GoalsCompanion(
            id: Value(raw['id'] as String),
            accountId: Value(raw['account_id'] as String),
            name: Value(raw['name'] as String),
            allocationBasisPoints: Value(raw['allocation_basis_points'] as int),
            targetAmountMinorUnits: Value(raw['target_amount_minor_units'] as int),
            deadline: Value(raw['deadline'] != null ? DateTime.parse(raw['deadline'] as String) : null),
            createdAt: Value(DateTime.parse(raw['created_at'] as String)),
            updatedAt: Value(DateTime.parse(raw['updated_at'] as String)),
          ));
          downloaded++;
        }

        for (final raw in (remoteTransactions as List)) {
          await db.into(db.transactions).insertOnConflictUpdate(TransactionsCompanion(
            id: Value(raw['id'] as String),
            type: Value(TransactionType.values[raw['type'] as int]),
            amountMinorUnits: Value(raw['amount_minor_units'] as int),
            date: Value(DateTime.parse(raw['date'] as String)),
            title: Value(raw['title'] as String?),
            createdAt: Value(DateTime.parse(raw['created_at'] as String)),
            updatedAt: Value(DateTime.parse(raw['updated_at'] as String)),
          ));
          downloaded++;
        }

        for (final raw in (remoteEntries as List)) {
          await db.into(db.ledgerEntries).insertOnConflictUpdate(LedgerEntriesCompanion(
            id: Value(raw['id'] as String),
            transactionId: Value(raw['transaction_id'] as String),
            accountId: Value(raw['account_id'] as String),
            amountMinorUnits: Value(raw['amount_minor_units'] as int),
            createdAt: Value(DateTime.parse(raw['created_at'] as String)),
          ));
          downloaded++;
        }

        for (final raw in (remoteSettings as List)) {
          final key = raw['key'] as String;
          if (key != 'supabase_last_synced_at') {
            await db.into(db.appSettings).insertOnConflictUpdate(AppSettingEntity(
              key: key,
              value: raw['value'] as String,
            ));
          }
        }
      });
    } finally {
      await db.customStatement('PRAGMA foreign_keys = ON');
    }

    // ─── STEP 3: UPDATE LAST SYNC TIMESTAMP ───────────────────────────────
    if (skipLocalPush && downloaded > 0) {
      await db.into(db.appSettings).insertOnConflictUpdate(const AppSettingEntity(
        key: 'is_onboarding_complete',
        value: 'true',
      ));
    }

    _lastSyncedAt = syncStartTime;
    await db.into(db.appSettings).insertOnConflictUpdate(AppSettingEntity(
      key: 'supabase_last_synced_at',
      value: syncStartTime.toIso8601String(),
    ));

    return SyncResult(
      success: true,
      uploadedCount: uploaded,
      downloadedCount: downloaded,
    );
  }

  Future<void> wipeCloudData() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    // Delete in reverse dependency order
    await supabase.from('ledger_entries').delete().eq('user_id', user.id);
    await supabase.from('transactions').delete().eq('user_id', user.id);
    await supabase.from('goals').delete().eq('user_id', user.id);
    await supabase.from('allocation_rules').delete().eq('user_id', user.id);
    await supabase.from('allocation_configs').delete().eq('user_id', user.id);
    await supabase.from('categories').delete().eq('user_id', user.id);
    await supabase.from('accounts').delete().eq('user_id', user.id);
    await supabase.from('app_settings').delete().eq('user_id', user.id);

    _lastSyncedAt = null;
  }

  String _formatSyncError(Object e) {
    final msg = e.toString().toLowerCase();
    if (e is TimeoutException || msg.contains('timed out') || msg.contains('timeout')) {
      return 'Connection timed out. Offline changes are saved locally and will sync once reconnected.';
    }
    if (msg.contains('socketexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('network is unreachable') ||
        msg.contains('connection refused') ||
        msg.contains('connection reset') ||
        msg.contains('clientexception') ||
        msg.contains('handshakeexception')) {
      return 'Device is offline. Changes are saved locally and will sync automatically when back online.';
    }
    return e.toString();
  }
}
