import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/balance_service.dart';
import '../../core/services/financial_service.dart';
import '../../core/services/goal_service.dart';
import '../../core/services/transaction_service.dart';
import '../../core/services/configuration_service.dart';
import 'database_provider.dart';
import 'repository_providers.dart';
import 'onboarding_providers.dart';

final balanceServiceProvider = Provider<BalanceService>((ref) {
  return BalanceService(ref.watch(databaseProvider));
});

final financialServiceProvider = Provider<FinancialService>((ref) {
  return FinancialService(
    db: ref.watch(databaseProvider),
    transactionRepo: ref.watch(transactionRepositoryProvider),
    balanceService: ref.watch(balanceServiceProvider),
  );
});

final goalServiceProvider = Provider<GoalService>((ref) {
  final db = ref.watch(databaseProvider);
  final balanceService = ref.watch(balanceServiceProvider);
  return GoalService(db, balanceService);
});

final transactionServiceProvider = Provider<TransactionService>((ref) {
  return TransactionService(ref.watch(transactionRepositoryProvider));
});

final configurationServiceProvider = Provider<ConfigurationService>((ref) {
  return ConfigurationService(
    db: ref.watch(databaseProvider),
    categoryRepo: ref.watch(categoryRepositoryProvider),
    settingsRepo: ref.watch(appSettingsRepositoryProvider),
    balanceService: ref.watch(balanceServiceProvider),
  );
});
