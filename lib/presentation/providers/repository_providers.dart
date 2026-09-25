import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/repositories/category_repository.dart';
import '../../core/database/repositories/transaction_repository.dart';
import '../../core/database/repositories/account_repository.dart';
import 'database_provider.dart';

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(ref.watch(databaseProvider));
});

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(databaseProvider));
});

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  return AccountRepository(ref.watch(databaseProvider));
});
