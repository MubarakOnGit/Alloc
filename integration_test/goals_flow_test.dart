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

  testWidgets('Goals Flow Test', (tester) async {
    final db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
      ],
      child: const AllocApp(),
    ));
    await tester.pumpAndSettle();

    // 1. Onboarding - 4 Continue taps + Start
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start using Alloc'));
    await tester.pumpAndSettle();

    // 2. Navigate to Goals tab
    await tester.tap(find.byIcon(Icons.flag_outlined));
    await tester.pumpAndSettle();

    // 3. Open GoalEditorSheet via the Goals-screen FAB
    await tester.tap(find.byType(FloatingActionButton).first);
    await tester.pump();
    // Wait for goalsProgressProvider to load (avoids CircularProgressIndicator never settling)
    await tester.pump(const Duration(seconds: 3));

    // The sheet now has TWO text fields:
    // [0] Goal Name
    // [1] Target Amount (AppAmountField)
    expect(find.byType(TextField), findsWidgets);

    // Enter goal name
    await tester.enterText(find.byType(TextField).first, 'Buy Laptop');
    await tester.pump();

    // Enter target amount (second TextField)
    await tester.enterText(find.byType(TextField).last, '5000');
    await tester.pump();

    // With no other goals, "This Goal" slider starts at 100% (10000 bp) → valid
    // Tap Create Goal
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Goal'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    // Goal balance starts at 0, target is 5000. Display: "0.0 / 5000.0"
    expect(find.text('0.0 / 5000.0'), findsOneWidget);
    expect(find.text('0.0%'), findsOneWidget);

    // 4. Navigate to Dashboard and add Income AED 1000
    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await tester.pumpAndSettle();

    // Open action sheet via outer MainShell FAB (last in tree)
    await tester.tap(find.byType(FloatingActionButton).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Income'));
    await tester.pump();
    // Wait for IncomeScreen providers to load
    await tester.pump(const Duration(seconds: 3));

    expect(find.byType(TextField), findsWidgets);
    await tester.enterText(find.byType(TextField).first, '1000');
    await tester.pump();

    final addIncomeButton = find.widgetWithText(ElevatedButton, 'Add Income');
    expect(addIncomeButton, findsOneWidget);
    await tester.tap(addIncomeButton);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    // Dashboard should show category balances
    // Goals (20% of 1000 = 200) — but the category account now shows 0 (Tier 2 routed directly)
    // Other categories: Necessities 500, Personal 200, Emergency 100
    expect(find.text('500.00'), findsWidgets);

    // 5. Navigate back to Goals and verify updated balance
    // Goals: 20% of 1000 = 200 → 100% goes to "Buy Laptop" → goal balance = 200
    await tester.tap(find.byIcon(Icons.flag_outlined));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));

    // Goal "Buy Laptop": balance=200 (AED 200 / 100 = 2.0 minorUnits/100)
    // Wait: currentBalanceMinorUnits = 20000 (in cents), 20000/100 = 200.0
    // target = 500000 minor units → 5000.0
    expect(find.text('200.0 / 5000.0'), findsOneWidget);
    expect(find.text('4.0%'), findsOneWidget); // 200/5000 = 4%

    // 6. Edit Goal — change target to 1000
    await tester.tap(find.byIcon(Icons.edit));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));

    // Clear and update target amount field
    await tester.enterText(find.byType(TextField).last, '1000');
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save Goal'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('200.0 / 1000.0'), findsOneWidget);
    expect(find.text('20.0%'), findsOneWidget); // 200/1000 = 20%

    // 7. Delete Goal — financial balances must be unchanged.
    // Note: since goal has ledger history (income was routed to it), delete should fail.
    // Let's instead verify this guard works:
    await tester.tap(find.byIcon(Icons.edit));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.text('Delete Goal'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    // Delete should have shown an error snackbar because the goal has ledger history.
    // The goal should still be present.
    expect(find.text('200.0 / 1000.0'), findsOneWidget);
  });
}
