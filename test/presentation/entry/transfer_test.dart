import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'package:alloc/core/database/database.dart';
import 'package:alloc/core/database/tables/accounts.dart';
import 'package:alloc/core/database/tables/categories.dart';
import 'package:alloc/presentation/providers/database_provider.dart';
import 'package:alloc/presentation/screens/entry/transfer/transfer_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));

    // Seed internal accounts
    await db.into(db.accounts).insert(AccountsCompanion.insert(
      id: 'int-1',
      type: AccountType.internal,
      name: 'Necessities Internal',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ));
    await db.into(db.accounts).insert(AccountsCompanion.insert(
      id: 'int-2',
      type: AccountType.internal,
      name: 'Personal Internal',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ));

    // Seed categories
    await db.into(db.categories).insert(CategoriesCompanion.insert(
      id: 'cat-1',
      name: 'Necessities',
      accountId: const Value('int-1'),
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ));
    await db.into(db.categories).insert(CategoriesCompanion.insert(
      id: 'cat-2',
      name: 'Personal',
      accountId: const Value('int-2'),
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ));
  });

  tearDown(() async {
    await db.close();
  });

  Widget createWidgetUnderTest() {
    return ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
      ],
      child: const MaterialApp(
        home: Scaffold(body: TransferScreen()),
      ),
    );
  }

  testWidgets('Submit button is disabled initially', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    final submitBtn = find.widgetWithText(ElevatedButton, 'Confirm transfer');
    await tester.scrollUntilVisible(submitBtn, 200, scrollable: find.byType(Scrollable).first);
    expect(submitBtn, findsOneWidget);
    
    final btn = tester.widget<ElevatedButton>(submitBtn);
    expect(btn.onPressed, null);
  });

  testWidgets('Entering positive amount enables button when different categories selected', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle(); 

    final amountField = find.byType(TextField).first;
    await tester.enterText(amountField, '100.00');
    await tester.pumpAndSettle();

    final submitBtn = find.widgetWithText(ElevatedButton, 'Confirm transfer');
    await tester.scrollUntilVisible(submitBtn, 200, scrollable: find.byType(Scrollable).first);
    final btn = tester.widget<ElevatedButton>(submitBtn);
    
    // Automatically selects index 0 for From and index 1 for To
    expect(btn.onPressed != null, true);
  });

  testWidgets('Same category selection disables button', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    final amountField = find.byType(TextField).first;
    await tester.enterText(amountField, '100.00');
    await tester.pumpAndSettle();

    // Change destination to be same as source
    final dropdowns = find.byType(DropdownButton<String>);
    await tester.ensureVisible(dropdowns.last);
    await tester.pumpAndSettle();
    await tester.tap(dropdowns.last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Necessities').last);
    await tester.pumpAndSettle();

    final submitBtn = find.widgetWithText(ElevatedButton, 'Confirm transfer');
    await tester.scrollUntilVisible(submitBtn, 200, scrollable: find.byType(Scrollable).first);
    final btn = tester.widget<ElevatedButton>(submitBtn);
    
    expect(btn.onPressed, null);
  });
}
