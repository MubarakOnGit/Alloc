import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'package:alloc/core/database/database.dart';
import 'package:alloc/core/database/tables/accounts.dart';
import 'package:alloc/presentation/providers/database_provider.dart';
import 'package:alloc/presentation/screens/entry/income/income_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));
    
    // Seed an external account so the dropdown works
    await db.into(db.accounts).insert(AccountsCompanion.insert(
      id: 'ext-1',
      type: AccountType.external,
      name: 'General Income',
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
        home: Scaffold(body: IncomeScreen()),
      ),
    );
  }

  testWidgets('Submit button is disabled initially', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    final submitBtn = find.widgetWithText(ElevatedButton, 'Confirm income');
    await tester.scrollUntilVisible(submitBtn, 200, scrollable: find.byType(Scrollable).first);
    expect(submitBtn, findsOneWidget);
    
    final btn = tester.widget<ElevatedButton>(submitBtn);
    expect(btn.onPressed, null);
  });

  testWidgets('Entering positive amount enables button', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle(); // wait for external accounts to load

    final amountField = find.byType(TextField).first;
    await tester.enterText(amountField, '1000.50');
    await tester.pumpAndSettle();

    final submitBtn = find.widgetWithText(ElevatedButton, 'Confirm income');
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

    final submitBtn1 = find.widgetWithText(ElevatedButton, 'Confirm income');
    await tester.scrollUntilVisible(submitBtn1, 200, scrollable: find.byType(Scrollable).first);
    final btn1 = tester.widget<ElevatedButton>(submitBtn1);
    expect(btn1.onPressed, null);
  });

  testWidgets('Date and Note fields are removed for cleaner UX', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.text('DATE RECEIVED'), findsNothing);
    expect(find.text('NOTE (OPTIONAL)'), findsNothing);
  });

  testWidgets('Source selector opens and shows presets with add button', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    // Tap the income source card to open selector sheet
    final sourceCard = find.text('INCOME SOURCE / METHOD');
    expect(sourceCard, findsOneWidget);
    await tester.tap(sourceCard);
    await tester.pumpAndSettle();

    // Selector sheet is displayed
    expect(find.text('Income Method / Source'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Add'), findsOneWidget);

    // Presets exist
    expect(find.text('Salary'), findsOneWidget);
    expect(find.text('Freelance'), findsOneWidget);
  });
}
