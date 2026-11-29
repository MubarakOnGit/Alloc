import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/domain/transaction.dart';
import 'service_providers.dart';
import 'balance_providers.dart';
import 'dashboard_providers.dart';
import 'auth_provider.dart';
import 'statistics_providers.dart';
import 'sync_provider.dart';
import 'transaction_providers.dart';

// ─── State ────────────────────────────────────────────────────────────────────

class FinancialMutationState {
  final bool isLoading;
  final String? error;

  const FinancialMutationState({this.isLoading = false, this.error});
}

// ─── Controller (Riverpod 3.x Notifier) ──────────────────────────────────────

class FinancialController extends Notifier<FinancialMutationState> {
  @override
  FinancialMutationState build() => const FinancialMutationState();

  void _invalidateReads() {
    ref.invalidate(totalInternalBalanceProvider);
    ref.invalidate(categoryBalanceProvider);
    ref.invalidate(totalIncomeProvider);
    ref.invalidate(totalExpensesProvider);
    ref.invalidate(dashboardStateProvider);
    ref.invalidate(categorySpendingMapProvider);
    ref.invalidate(transactionHistoryProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(monthlyTrendProvider);

    if (ref.read(currentUserProvider) != null) {
      Future.microtask(() => ref.read(syncNotifierProvider.notifier).syncNow());
    }
  }

  Future<void> addIncome({
    required FinancialTransaction transaction,
    required String externalSourceAccountId,
  }) async {
    state = const FinancialMutationState(isLoading: true);
    try {
      await ref.read(financialServiceProvider).addIncome(
            transaction: transaction,
            externalSourceAccountId: externalSourceAccountId,
          );
      _invalidateReads();
      state = const FinancialMutationState(isLoading: false);
    } catch (e) {
      state = FinancialMutationState(isLoading: false, error: _format(e));
    }
  }

  Future<void> addExpense({
    required FinancialTransaction transaction,
    required String categoryId,
    required String externalSinkAccountId,
  }) async {
    state = const FinancialMutationState(isLoading: true);
    try {
      await ref.read(financialServiceProvider).addExpense(
            transaction: transaction,
            categoryId: categoryId,
            externalSinkAccountId: externalSinkAccountId,
          );
      _invalidateReads();
      state = const FinancialMutationState(isLoading: false);
    } catch (e) {
      state = FinancialMutationState(isLoading: false, error: _format(e));
    }
  }

  Future<void> transfer({
    required FinancialTransaction transaction,
    required String sourceCategoryId,
    required String destinationCategoryId,
  }) async {
    state = const FinancialMutationState(isLoading: true);
    try {
      await ref.read(financialServiceProvider).transfer(
            transaction: transaction,
            sourceCategoryId: sourceCategoryId,
            destinationCategoryId: destinationCategoryId,
          );
      _invalidateReads();
      state = const FinancialMutationState(isLoading: false);
    } catch (e) {
      state = FinancialMutationState(isLoading: false, error: _format(e));
    }
  }

  Future<void> transferByAccount({
    required FinancialTransaction transaction,
    required String sourceAccountId,
    required String destinationAccountId,
  }) async {
    state = const FinancialMutationState(isLoading: true);
    try {
      await ref.read(financialServiceProvider).transferByAccount(
            transaction: transaction,
            sourceAccountId: sourceAccountId,
            destinationAccountId: destinationAccountId,
          );
      _invalidateReads();
      state = const FinancialMutationState(isLoading: false);
    } catch (e) {
      state = FinancialMutationState(isLoading: false, error: _format(e));
    }
  }

  String _format(Object e) {
    final msg = e.toString();
    for (final prefix in [
      'InsufficientBalanceException: ',
      'InvalidAllocationException: ',
      'InvalidCategoryException: ',
    ]) {
      if (msg.contains(prefix)) return msg.split(prefix).last;
    }
    return msg;
  }
}

final financialControllerProvider =
    NotifierProvider<FinancialController, FinancialMutationState>(
  FinancialController.new,
);
