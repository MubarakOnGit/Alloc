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
import 'package:alloc/presentation/screens/entry/expense/expense_screen.dart';
import 'package:alloc/presentation/components/app_balance_display.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Complete Expense Flow and Overdraft Integration Test', (tester) async {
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

    // 2. Dashboard reached
    expect(find.text('Total Balance'), findsOneWidget);
    
    // 3. Add Income (AED 1,000)
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();

    final incomeAmountField = find.byType(TextField);
    await tester.enterText(incomeAmountField, '1000');
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Income'));
    await tester.pumpAndSettle();
    expect(find.byType(IncomeScreen), findsNothing);

    // Verify initial balances
    expect(find.text('1,000'), findsOneWidget);
    expect(find.text('500.00'), findsOneWidget); // Necessities

    // 4. Add Expense (AED 100)
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expense'));
    await tester.pumpAndSettle();

    expect(find.byType(ExpenseScreen), findsOneWidget);

    final expenseAmountField = find.byType(TextField);
    await tester.enterText(expenseAmountField, '100');
    await tester.pumpAndSettle();

    // Necessities and General Expense should be auto-selected (first item)
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Expense'));
    await tester.pumpAndSettle();
    expect(find.byType(ExpenseScreen), findsNothing);

    // Verify balances updated
    expect(find.text('900'), findsOneWidget); // Total
    expect(find.text('400.00'), findsOneWidget); // Necessities

    // 5. Test Exact Balance (AED 400 expense)
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expense'));
    await tester.pumpAndSettle();

    final exactAmountField = find.byType(TextField);
    await tester.enterText(exactAmountField, '400');
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Expense'));
    await tester.pumpAndSettle();

    // Necessities should be 0, Total should be 500 (since 200+200+100 remain)
    expect(find.text('500'), findsOneWidget); // Total
    // 0 is displayed as "0" and ".00"
    expect(find.text('0.00'), findsOneWidget); // Necessities

    // 6. Test Overdraft (Attempt 0.01 AED)
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expense'));
    await tester.pumpAndSettle();

    final overdraftField = find.byType(TextField);
    await tester.enterText(overdraftField, '0.01');
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Expense'));
    await tester.pumpAndSettle();

    // Screen should NOT close, snackbar should appear
    expect(find.byType(ExpenseScreen), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.textContaining('Insufficient balance'), findsOneWidget);

    // Close the sheet manually to check dashboard
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    // Verify Dashboard balances are unchanged
    expect(find.text('500'), findsOneWidget); // Total
    expect(find.text('0.00'), findsOneWidget); // Necessities

    // Verify Database state directly
    final txCount = await db.select(db.transactions).get();
    expect(txCount.length, 3); // 1 income, 2 expenses

    final ledgerCount = await db.select(db.ledgerEntries).get();
    expect(ledgerCount.length, 1 + 4 + 2 + 2); // Income(-1) + Splits(4) + Expense1(-1,+1) + Expense2(-1,+1) = 9

    await db.close();
  });
}
