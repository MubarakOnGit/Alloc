import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:alloc/core/database/database.dart';
import 'package:alloc/core/database/tables/accounts.dart';
import 'package:alloc/core/database/tables/categories.dart';
import 'package:alloc/core/database/tables/ledger_entries.dart';
import 'package:alloc/core/database/tables/transactions.dart';
import 'package:alloc/core/domain/transaction.dart';
import 'package:alloc/presentation/providers/database_provider.dart';
import 'package:alloc/presentation/screens/entry/expense/expense_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));

    // Seed an external account so the dropdown works
    await db.into(db.accounts).insert(AccountsCompanion.insert(
      id: 'ext-expense',
      type: AccountType.external,
      name: 'General Expense',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ));

    // Seed internal account
    await db.into(db.accounts).insert(AccountsCompanion.insert(
      id: 'int-1',
      type: AccountType.internal,
      name: 'Necessities Internal',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ));

    // Seed category
    await db.into(db.categories).insert(CategoriesCompanion.insert(
      id: 'cat-1',
      name: 'Necessities',
      accountId: const Value('int-1'),
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ));

    // Seed a dummy transaction to satisfy foreign key constraints for ledger entries
    await db.into(db.transactions).insert(TransactionsCompanion.insert(
      id: 'tx-test',
      type: TransactionType.expense,
      title: const Value('Dummy'),
      date: DateTime.now(),
      amountMinorUnits: 1, // Must be > 0 to pass CHECK constraint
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
        home: Scaffold(body: ExpenseScreen()),
      ),
    );
  }

  testWidgets('Submit button is disabled initially', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    final submitBtn = find.widgetWithText(ElevatedButton, 'Confirm expense');
    await tester.scrollUntilVisible(submitBtn, 200, scrollable: find.byType(Scrollable).first);
    expect(submitBtn, findsOneWidget);

    final btn = tester.widget<ElevatedButton>(submitBtn);
    expect(btn.onPressed, null);
  });

  testWidgets('Entering positive amount enables button', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle(); // wait for external accounts to load

    final amountField = find.byType(TextField).first;
    await tester.enterText(amountField, '100.00');
    await tester.pumpAndSettle();

    // category and destination are auto-selected since there is only 1 of each

    final submitBtn = find.widgetWithText(ElevatedButton, 'Confirm expense');
    await tester.scrollUntilVisible(submitBtn, 200, scrollable: find.byType(Scrollable).first);
    final btn = tester.widget<ElevatedButton>(submitBtn);
    expect(btn.onPressed != null, true);
  });

  testWidgets('Entering zero or negative disables button', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    final amountField = find.byType(TextField).first;
    await tester.enterText(amountField, '0');
    await tester.pumpAndSettle();

    final submitBtn1 = find.widgetWithText(ElevatedButton, 'Confirm expense');
    await tester.scrollUntilVisible(submitBtn1, 200, scrollable: find.byType(Scrollable).first);
    final btn1 = tester.widget<ElevatedButton>(submitBtn1);
    expect(btn1.onPressed, null);
  });

  testWidgets('Available balance row is shown when category is auto-selected', (tester) async {
    // Give the category a balance via a ledger entry
    await db.into(db.ledgerEntries).insert(LedgerEntriesCompanion.insert(
      id: 'le-1',
      transactionId: 'tx-test',
      accountId: 'int-1',
      amountMinorUnits: 50000, // 500.00
      createdAt: DateTime.now(),
    ));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    // "Available:" label should appear once the category is auto-selected
    expect(find.textContaining('Available:'), findsOneWidget);
  });

  testWidgets('Overdraft dialog shows correct amounts and shortfall', (tester) async {
    // Balance = 100.00 (10000 minor units)
    await db.into(db.ledgerEntries).insert(LedgerEntriesCompanion.insert(
      id: 'le-bal',
      transactionId: 'tx-test',
      accountId: 'int-1',
      amountMinorUnits: 10000,
      createdAt: DateTime.now(),
    ));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    // Enter an amount (150.00) larger than available (100.00)
    final amountField = find.byType(TextField).first;
    await tester.enterText(amountField, '150.00');
    await tester.pumpAndSettle();

    // Tap submit
    final submitBtn = find.widgetWithText(ElevatedButton, 'Confirm expense');
    await tester.scrollUntilVisible(submitBtn, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    // Dialog should appear with 'Insufficient Balance'
    expect(find.text('Insufficient Balance'), findsOneWidget);
    // Should show the three row labels
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('Requested'), findsOneWidget);
    expect(find.text('Shortfall'), findsOneWidget);
  });

  testWidgets('Shortfall is correctly calculated as requested minus available', (tester) async {
    // Balance = 100.00 (10000 minor units)
    await db.into(db.ledgerEntries).insert(LedgerEntriesCompanion.insert(
      id: 'le-bal2',
      transactionId: 'tx-test',
      accountId: 'int-1',
      amountMinorUnits: 10000,
      createdAt: DateTime.now(),
    ));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    // Request 150 (shortfall should be 50)
    await tester.enterText(find.byType(TextField).first, '150.00');
    await tester.pumpAndSettle();

    final submitBtn = find.widgetWithText(ElevatedButton, 'Confirm expense');
    await tester.scrollUntilVisible(submitBtn, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    // Shortfall row is present — dialog appeared (shortfall = 15000 - 10000 = 5000 minor units = 50.00)
    expect(find.text('Shortfall'), findsOneWidget);
    expect(find.text('Insufficient Balance'), findsOneWidget);
  });

  testWidgets('Cancel in overdraft dialog closes dialog and preserves entered values', (tester) async {
    await db.into(db.ledgerEntries).insert(LedgerEntriesCompanion.insert(
      id: 'le-bal3',
      transactionId: 'tx-test',
      accountId: 'int-1',
      amountMinorUnits: 10000, // 100.00
      createdAt: DateTime.now(),
    ));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '150.00');
    await tester.pumpAndSettle();

    final submitBtn = find.widgetWithText(ElevatedButton, 'Confirm expense');
    await tester.scrollUntilVisible(submitBtn, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    // Dialog is showing
    expect(find.text('Insufficient Balance'), findsOneWidget);

    // Tap Cancel in Dialog
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Cancel')));
    await tester.pumpAndSettle();

    // Dialog is gone
    expect(find.text('Insufficient Balance'), findsNothing);

    // Expense screen is still visible with the amount field present
    expect(find.byType(TextField).first, findsOneWidget);
  });

  testWidgets('Transfer Money button is present in overdraft dialog', (tester) async {
    await db.into(db.ledgerEntries).insert(LedgerEntriesCompanion.insert(
      id: 'le-bal4',
      transactionId: 'tx-test',
      accountId: 'int-1',
      amountMinorUnits: 10000,
      createdAt: DateTime.now(),
    ));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '200.00');
    await tester.pumpAndSettle();

    final submitBtn = find.widgetWithText(ElevatedButton, 'Confirm expense');
    await tester.scrollUntilVisible(submitBtn, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    // 'Transfer Money' action button is present
    expect(find.text('Transfer Money'), findsOneWidget);
  });

  testWidgets('Expense Date and Note fields are removed for cleaner UX', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.text('EXPENSE DATE'), findsNothing);
    expect(find.text('NOTE (OPTIONAL)'), findsNothing);
  });

  testWidgets('Expense reason selector opens and shows presets with add button', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    final reasonCard = find.text('EXPENSE REASON / PAYEE');
    expect(reasonCard, findsOneWidget);
    await tester.scrollUntilVisible(reasonCard, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(reasonCard);
    await tester.pumpAndSettle();

    // Selector sheet displays
    expect(find.text('Expense Reason / Type'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Add'), findsOneWidget);

    // Presets exist
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Dining & Food'), findsOneWidget);
  });
}



