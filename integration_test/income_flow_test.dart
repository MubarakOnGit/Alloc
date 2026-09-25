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
import 'package:alloc/presentation/components/app_balance_display.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Complete Income Flow Integration Test', (tester) async {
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

    await tester.tap(find.text('Continue')); // Allocation (should be valid 100%)
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start using Alloc')); // Ready
    await tester.pumpAndSettle();

    // 2. Dashboard reached
    expect(find.text('Total Balance'), findsOneWidget);
    // AppBalanceDisplay is present and shows zero balance
    expect(find.byType(AppBalanceDisplay), findsOneWidget);

    // 3. Open Income Sheet via FAB
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();

    expect(find.byType(IncomeScreen), findsOneWidget);

    // 4. Fill and Submit Income: AED 1,000
    final amountField = find.byType(TextField);
    await tester.enterText(amountField, '1000');
    await tester.pumpAndSettle();

    // Source should be auto-selected (General Income seeded during onboarding)
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Income'));
    await tester.pumpAndSettle();

    // 5. Sheet should dismiss
    expect(find.byType(IncomeScreen), findsNothing);

    // 6. Dashboard should reflect new balances
    // AppBalanceDisplay renders "1,000" + ".00" + "AED" as separate Text widgets
    expect(find.text('1,000'), findsOneWidget);

    // Category balances (50/20/20/10 of AED 1000):
    // Dashboard renders (balance / 100).toStringAsFixed(2)
    expect(find.text('500.00'), findsOneWidget);  // Necessities
    expect(find.text('200.00'), findsNWidgets(2)); // Personal + Goals
    expect(find.text('100.00'), findsOneWidget);  // Emergency

    await db.close();
  });
}
