import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'package:alloc/core/database/database.dart';
import 'package:alloc/presentation/app.dart';
import 'package:alloc/presentation/providers/database_provider.dart';
import 'package:alloc/presentation/screens/entry/income/income_screen.dart';
import 'package:alloc/presentation/screens/entry/transfer/transfer_screen.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Complete Transfer Flow, Exact Balance, Overdraft, and Same-Category Tests', (tester) async {
    final db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
      ],
      child: const AllocApp(),
    ));

    await tester.pumpAndSettle();

    // 1. Complete onboarding to get to Dashboard
    await tester.tap(find.text('Continue')); // Intro
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue')); // Currency
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue')); // Categories
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue')); // Allocation
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start using Alloc')); // Ready
    await tester.pumpAndSettle();

    // 2. Add Income (AED 1,000)
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();

    final incomeAmountField = find.byType(TextField);
    await tester.enterText(incomeAmountField, '1000');
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Income'));
    await tester.pumpAndSettle();

    // Verify initial balances
    expect(find.text('1,000'), findsOneWidget); // Total Balance
    expect(find.text('500.00'), findsOneWidget); // Necessities (50%)
    expect(find.text('200.00'), findsNWidgets(2)); // Personal and Goals (20% each)

    // 3. Transfer AED 100 Necessities -> Personal
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();

    final transferField = find.byType(TextField);
    await tester.enterText(transferField, '100');
    await tester.pumpAndSettle();

    // Auto-selected From: Necessities, To: Personal
    await tester.tap(find.widgetWithText(ElevatedButton, 'Transfer'));
    await tester.pumpAndSettle();
    expect(find.byType(TransferScreen), findsNothing); // Sheet dismissed

    // Verify dashboard balances
    expect(find.text('1,000'), findsOneWidget); // Total Balance remains unchanged
    expect(find.text('400.00'), findsOneWidget); // Necessities decreased
    expect(find.text('300.00'), findsOneWidget); // Personal increased

    // 4. Transfer exact balance (AED 400) Necessities -> Personal
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();

    final exactAmountField = find.byType(TextField);
    await tester.enterText(exactAmountField, '400');
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Transfer'));
    await tester.pumpAndSettle();

    // Verify dashboard balances
    expect(find.text('1,000'), findsOneWidget); // Total Balance remains unchanged
    expect(find.text('0.00'), findsOneWidget); // Necessities is empty
    expect(find.text('700.00'), findsOneWidget); // Personal increased to 300+400

    // Capture state before failed transfers
    final preFailTxCount = (await db.select(db.transactions).get()).length;
    final preFailLedgerCount = (await db.select(db.ledgerEntries).get()).length;

    // 5. Attempt overdraft (AED 0.01) from Necessities
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();

    final overdraftField = find.byType(TextField);
    await tester.enterText(overdraftField, '0.01');
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Transfer'));
    await tester.pumpAndSettle();

    // Error should show, sheet remains open
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.textContaining('Insufficient balance'), findsOneWidget);
    
    // Check state unchanged
    var currentTxCount = (await db.select(db.transactions).get()).length;
    var currentLedgerCount = (await db.select(db.ledgerEntries).get()).length;
    expect(currentTxCount, preFailTxCount);
    expect(currentLedgerCount, preFailLedgerCount);

    // 6. Attempt same-category transfer (Personal -> Personal)
    // First, clear the previous snackbar by waiting or tapping outside, or just interacting
    // Change From to Personal
    final dropdowns = find.byType(DropdownButton<String>);
    await tester.tap(dropdowns.first); // From Category
    await tester.pumpAndSettle();
    await tester.tap(find.text('Personal').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '50'); // Valid amount
    await tester.pumpAndSettle();

    // The submit button should be disabled because From == To
    final submitBtn = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Transfer'));
    expect(submitBtn.onPressed, null);

    // Verify DB still unchanged
    currentTxCount = (await db.select(db.transactions).get()).length;
    currentLedgerCount = (await db.select(db.ledgerEntries).get()).length;
    expect(currentTxCount, preFailTxCount);
    expect(currentLedgerCount, preFailLedgerCount);

    await db.close();
  });
}
