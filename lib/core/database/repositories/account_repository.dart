import 'package:drift/drift.dart';
import '../database.dart';
import '../tables/accounts.dart';

class AccountRepository {
  final AppDatabase db;

  AccountRepository(this.db);

  Future<List<AccountEntity>> getExternalAccounts() async {
    return await (db.select(db.accounts)
          ..where((a) => a.type.equals(AccountType.external.index)))
        .get();
  }

  Future<AccountEntity?> getAccountById(String id) async {
    return await (db.select(db.accounts)..where((a) => a.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> createAccount(AccountEntity account) async {
    await db.into(db.accounts).insert(account, mode: InsertMode.insertOrIgnore);
  }
}
