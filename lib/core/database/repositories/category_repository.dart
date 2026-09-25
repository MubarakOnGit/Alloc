import 'package:drift/drift.dart';
import '../../domain/category.dart';
import '../database.dart';

class CategoryRepository {
  final AppDatabase db;

  CategoryRepository(this.db);

  /// Saves a category. If it has an accountId, it ensures it doesn't violate the uniqueness constraint.
  Future<void> saveCategory(Category category, {String? accountId}) async {
    await db.into(db.categories).insert(
      CategoriesCompanion.insert(
        id: category.id,
        accountId: Value(accountId),
        parentId: Value(category.parentId),
        name: category.name,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  Future<List<Category>> getAllCategories() async {
    final query = db.select(db.categories);
    final rows = await query.get();
    return rows
        .map((row) => Category(
              id: row.id,
              parentId: row.parentId,
              name: row.name,
            ))
        .toList();
  }

  /// Returns all categories together with their associated accountId.
  Future<List<CategoryEntityWithAccount>> getAllCategoriesWithAccounts() async {
    final query = db.select(db.categories);
    final rows = await query.get();
    return rows.map((row) => CategoryEntityWithAccount(
      category: Category(id: row.id, parentId: row.parentId, name: row.name),
      accountId: row.accountId,
    )).toList();
  }
}

class CategoryEntityWithAccount {
  final Category category;
  final String? accountId;

  const CategoryEntityWithAccount({required this.category, required this.accountId});

  bool get isSpendable => accountId != null;
}
