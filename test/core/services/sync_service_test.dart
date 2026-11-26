import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:alloc/core/database/database.dart';
import 'package:alloc/core/services/sync_service.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));
  });

  tearDown(() async {
    await db.close();
  });

  test('SyncService returns failure when user is not logged in', () async {
    final syncService = SyncService(
      db: db,
      supabase: SupabaseClient('https://example.supabase.co', 'dummy_key'),
    );

    final result = await syncService.sync();

    expect(result.success, false);
    expect(result.errorMessage, contains('not authenticated'));
  });
}
