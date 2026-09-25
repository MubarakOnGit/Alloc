import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/database.dart';

// Provides a singleton instance of the AppDatabase.
// In a real app, this should be initialized in main() and overridden,
// but since this opens a LazyDatabase in its constructor, we can just instantiate it.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});
