import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/database/database.dart';
import '../../core/database/tables/accounts.dart';
import 'repository_providers.dart';

final externalAccountsProvider = FutureProvider<List<AccountEntity>>((ref) async {
  final repo = ref.watch(accountRepositoryProvider);
  return await repo.getExternalAccounts();
});

class IncomeSourcesNotifier extends AsyncNotifier<List<AccountEntity>> {
  @override
  Future<List<AccountEntity>> build() async {
    final repo = ref.watch(accountRepositoryProvider);
    final all = await repo.getExternalAccounts();
    var sources = all.where((a) => !a.name.toLowerCase().contains('expense')).toList();

    // Default presets: Salary, Freelance, Business, Investments
    final existingNames = sources.map((s) => s.name.toLowerCase()).toSet();
    const defaults = ['Salary', 'Freelance', 'Business', 'Investments'];
    bool seededAny = false;
    final now = DateTime.now();

    for (final def in defaults) {
      if (!existingNames.contains(def.toLowerCase())) {
        await repo.createAccount(AccountEntity(
          id: const Uuid().v4(),
          type: AccountType.external,
          name: def,
          createdAt: now,
          updatedAt: now,
        ));
        seededAny = true;
      }
    }

    if (seededAny) {
      final updated = await repo.getExternalAccounts();
      sources = updated.where((a) => !a.name.toLowerCase().contains('expense')).toList();
    }

    return sources;
  }

  Future<AccountEntity> addSource(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError('Source name cannot be empty');
    final repo = ref.read(accountRepositoryProvider);
    final now = DateTime.now();
    final newAccount = AccountEntity(
      id: const Uuid().v4(),
      type: AccountType.external,
      name: trimmed,
      createdAt: now,
      updatedAt: now,
    );
    await repo.createAccount(newAccount);
    ref.invalidateSelf();
    return newAccount;
  }

  Future<bool> deleteSource(String id) async {
    final repo = ref.read(accountRepositoryProvider);
    final deleted = await repo.deleteExternalAccount(id);
    if (deleted) {
      ref.invalidateSelf();
    }
    return deleted;
  }
}

final incomeSourcesProvider =
    AsyncNotifierProvider<IncomeSourcesNotifier, List<AccountEntity>>(
        IncomeSourcesNotifier.new);

class ExpenseReasonsNotifier extends AsyncNotifier<List<AccountEntity>> {
  @override
  Future<List<AccountEntity>> build() async {
    final repo = ref.watch(accountRepositoryProvider);
    final all = await repo.getExternalAccounts();
    var reasons = all.where((a) {
      final n = a.name.toLowerCase();
      return !n.contains('income') &&
          !n.contains('salary') &&
          !n.contains('freelance') &&
          !n.contains('invest');
    }).toList();

    // Default presets: Groceries, Dining & Food, Transport, Shopping, Bills & Utilities, Entertainment
    final existingNames = reasons.map((s) => s.name.toLowerCase()).toSet();
    const defaults = [
      'Groceries',
      'Dining & Food',
      'Transport',
      'Shopping',
      'Bills & Utilities',
      'Entertainment',
      'General Expense',
    ];
    bool seededAny = false;
    final now = DateTime.now();

    for (final def in defaults) {
      if (!existingNames.contains(def.toLowerCase())) {
        await repo.createAccount(AccountEntity(
          id: const Uuid().v4(),
          type: AccountType.external,
          name: def,
          createdAt: now,
          updatedAt: now,
        ));
        seededAny = true;
      }
    }

    if (seededAny) {
      final updated = await repo.getExternalAccounts();
      return updated.where((a) {
        final n = a.name.toLowerCase();
        return !n.contains('income') &&
            !n.contains('salary') &&
            !n.contains('freelance') &&
            !n.contains('invest');
      }).toList();
    }

    return reasons;
  }

  Future<AccountEntity> addReason(String name) async {
    final repo = ref.read(accountRepositoryProvider);
    final trimmed = name.trim();
    final now = DateTime.now();
    final newAccount = AccountEntity(
      id: const Uuid().v4(),
      type: AccountType.external,
      name: trimmed,
      createdAt: now,
      updatedAt: now,
    );
    await repo.createAccount(newAccount);
    ref.invalidateSelf();
    return newAccount;
  }

  Future<bool> deleteReason(String id) async {
    final repo = ref.read(accountRepositoryProvider);
    final deleted = await repo.deleteExternalAccount(id);
    if (deleted) {
      ref.invalidateSelf();
    }
    return deleted;
  }
}

final expenseReasonsProvider =
    AsyncNotifierProvider<ExpenseReasonsNotifier, List<AccountEntity>>(
        ExpenseReasonsNotifier.new);

/// External sink accounts representing where expense money leaves (e.g., General Expense).
final expenseDestinationsProvider = FutureProvider<List<AccountEntity>>((ref) async {
  final accounts = await ref.watch(externalAccountsProvider.future);
  return accounts.where((a) => !a.name.toLowerCase().contains('income')).toList();
});
