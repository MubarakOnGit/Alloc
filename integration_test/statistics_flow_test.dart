import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'package:alloc/core/database/database.dart';
import 'package:alloc/presentation/app.dart';
import 'package:alloc/presentation/providers/database_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Statistics Flow Test', (tester) async {
    final db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
      ],
      child: const AllocApp(),
    ));
    await tester.pumpAndSettle();

    // 1. Onboarding
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    
    // Currency page
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Default Categories
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Default Allocations
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Finish
    await tester.tap(find.text('Start using Alloc'));
    await tester.pumpAndSettle();

    // 2. Add Income 1000
    await tester.tap(find.byType(FloatingActionButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).first, '1000');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Income'));
    await tester.pumpAndSettle();

    // 3. Add Expense 100 (from Necessities)
    await tester.tap(find.byType(FloatingActionButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expense'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).first, '100');
    await tester.pumpAndSettle();
    // Ensure Necessities is default selected, save Expense
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Expense'));
    await tester.pumpAndSettle();

    // 4. Add Transfer 50 (Necessities→Personal; already auto-selected by defaults)
    await tester.tap(find.byType(FloatingActionButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(TextField).first, '50');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Transfer'));
    await tester.pumpAndSettle();

    // 5. Navigate to Statistics tab
    await tester.tap(find.byIcon(Icons.bar_chart_rounded));
    await tester.pumpAndSettle();

    // 6. Verify Income = 1000, Expenses = 100 (Transfer NOT counted)
    expect(find.text('1000.0'), findsOneWidget); // Income
    expect(find.text('100.0'), findsOneWidget);  // Expenses
    
    // 7. Verify Category Spending shows Necessities
    expect(find.text('Necessities'), findsWidgets);

    await db.close();
  });
}
