import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/sync_service.dart';
import 'database_provider.dart';
import 'auth_provider.dart';
import 'dashboard_providers.dart';
import 'balance_providers.dart';
import 'transaction_providers.dart';
import 'category_providers.dart';
import 'goal_providers.dart';
import 'onboarding_providers.dart';
import 'settings_providers.dart';

final syncServiceProvider = Provider<SyncService>((ref) {
  final db = ref.watch(databaseProvider);
  final supabase = ref.watch(supabaseClientProvider);
  return SyncService(db: db, supabase: supabase);
});

class SyncState {
  final SyncStatus status;
  final String? errorMessage;
  final DateTime? lastSyncedAt;
  final int uploadedCount;
  final int downloadedCount;

  const SyncState({
    this.status = SyncStatus.idle,
    this.errorMessage,
    this.lastSyncedAt,
    this.uploadedCount = 0,
    this.downloadedCount = 0,
  });

  SyncState copyWith({
    SyncStatus? status,
    String? errorMessage,
    DateTime? lastSyncedAt,
    int? uploadedCount,
    int? downloadedCount,
  }) {
    return SyncState(
      status: status ?? this.status,
      errorMessage: errorMessage,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      uploadedCount: uploadedCount ?? this.uploadedCount,
      downloadedCount: downloadedCount ?? this.downloadedCount,
    );
  }
}

class SyncNotifier extends Notifier<SyncState> {
  @override
  SyncState build() {
    // When auth state changes, trigger sync if logged in
    ref.listen(currentUserProvider, (prev, next) {
      if (next != null && prev?.id != next.id) {
        Future.microtask(() => syncNow());
      }
    });

    return const SyncState();
  }

  Future<SyncResult> syncNow() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      state = state.copyWith(
        status: SyncStatus.error,
        errorMessage: 'Log in to sync with Supabase cloud.',
      );
      return const SyncResult(success: false, errorMessage: 'User not logged in');
    }

    state = state.copyWith(status: SyncStatus.syncing);

    final syncService = ref.read(syncServiceProvider);
    final result = await syncService.sync();

    if (result.success) {
      state = state.copyWith(
        status: SyncStatus.success,
        lastSyncedAt: DateTime.now(),
        uploadedCount: result.uploadedCount,
        downloadedCount: result.downloadedCount,
      );

      // Invalidate relevant UI state so data refreshes
      ref.invalidate(isOnboardingCompleteProvider);
      ref.invalidate(primaryCurrencyProvider);
      ref.invalidate(dashboardStateProvider);
      ref.invalidate(totalInternalBalanceProvider);
      ref.invalidate(categoryBalanceProvider);
      ref.invalidate(transactionHistoryProvider);
      ref.invalidate(categoryTreeProvider);
      ref.invalidate(goalsProgressProvider);
      ref.invalidate(unallocatedGoalsBalanceProvider);
    } else {
      state = state.copyWith(
        status: SyncStatus.error,
        errorMessage: result.errorMessage,
      );
    }

    return result;
  }
}

final syncNotifierProvider = NotifierProvider<SyncNotifier, SyncState>(() {
  return SyncNotifier();
});
