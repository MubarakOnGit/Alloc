import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/database.dart';
import 'repository_providers.dart';

final externalAccountsProvider = FutureProvider<List<AccountEntity>>((ref) async {
  final repo = ref.watch(accountRepositoryProvider);
  return await repo.getExternalAccounts();
});
