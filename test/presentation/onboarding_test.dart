import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'package:alloc/core/database/database.dart';
import 'package:alloc/presentation/components/app_button.dart';
import 'package:alloc/presentation/providers/database_provider.dart';
import 'package:alloc/presentation/screens/onboarding/onboarding_allocation_screen.dart';
import 'package:alloc/presentation/screens/onboarding/onboarding_intro_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));
  });

  tearDown(() async {
    await db.close();
  });

  Widget createAllocationWidgetUnderTest() {
    return ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
      ],
      child: const MaterialApp(
        home: OnboardingAllocationScreen(),
      ),
    );
  }

  Widget createIntroWidgetUnderTest() {
    return ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
      ],
      child: const MaterialApp(
        home: OnboardingIntroScreen(),
      ),
    );
  }

  testWidgets('Continue button is disabled when allocation != 100%', (tester) async {
    await tester.pumpWidget(createAllocationWidgetUnderTest());
    await tester.pumpAndSettle();

    // Since categories are empty (not bootstrapped in this isolation test),
    // total is 0%, which is invalid.
    final continueButton = find.widgetWithText(AppButton, 'Continue');
    expect(continueButton, findsOneWidget);
    
    // A disabled button in Flutter evaluates to null onPressed
    final buttonWidget = tester.widget<AppButton>(continueButton);
    expect(buttonWidget.onPressed, null);
  });

  testWidgets('OnboardingIntroScreen steps through 4 onboarding steps', (tester) async {
    await tester.pumpWidget(createIntroWidgetUnderTest());
    await tester.pumpAndSettle();

    // Step 0: Welcome
    expect(find.text('Give every\nrupee a purpose.'), findsOneWidget);
    expect(find.text('1 OF 4'), findsOneWidget);
    expect(find.text('Let’s get started'), findsOneWidget);

    // Tap to Step 1: Currency
    await tester.tap(find.text('Let’s get started'));
    await tester.pumpAndSettle();

    expect(find.text('Choose your\ncurrency.'), findsOneWidget);
    expect(find.text('2 OF 4'), findsOneWidget);
    expect(find.text('Indian Rupee'), findsOneWidget);

    // Tap to Step 2: Buckets
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Give your money\nits place.'), findsOneWidget);
    expect(find.text('3 OF 4'), findsOneWidget);
    expect(find.text('100% TOTAL'), findsOneWidget);

    // Tap to Step 3: Ready
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('You’re ready\nto take control.'), findsOneWidget);
    expect(find.text('4 OF 4'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
  });
}
