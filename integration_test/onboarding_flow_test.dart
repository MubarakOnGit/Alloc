import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'package:alloc/core/database/database.dart';
import 'package:alloc/presentation/app.dart';
import 'package:alloc/presentation/providers/database_provider.dart';
import 'package:alloc/presentation/screens/onboarding/onboarding_intro_screen.dart';
import 'package:alloc/presentation/screens/onboarding/onboarding_currency_screen.dart';
import 'package:alloc/presentation/screens/onboarding/onboarding_categories_screen.dart';
import 'package:alloc/presentation/screens/onboarding/onboarding_allocation_screen.dart';
import 'package:alloc/presentation/screens/onboarding/onboarding_ready_screen.dart';
import 'package:alloc/presentation/screens/main_shell.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Complete Onboarding Flow Integration Test', (tester) async {
    final db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
      ],
      child: const AllocApp(),
    ));

    // Wait for splash screen to resolve FutureProvider
    await tester.pumpAndSettle();

    // 1. Intro Screen
    expect(find.byType(OnboardingIntroScreen), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // 2. Currency Screen
    expect(find.byType(OnboardingCurrencyScreen), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // 3. Categories Screen (auto-bootstraps)
    expect(find.byType(OnboardingCategoriesScreen), findsOneWidget);
    expect(find.text('Necessities'), findsOneWidget);
    expect(find.text('Personal'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // 4. Allocation Screen
    expect(find.byType(OnboardingAllocationScreen), findsOneWidget);
    // Default should be 100% (50+20+20+10)
    expect(find.text('Total: 100%'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // 5. Ready Screen
    expect(find.byType(OnboardingReadyScreen), findsOneWidget);
    await tester.tap(find.text('Start using Alloc'));
    await tester.pumpAndSettle();

    // 6. Dashboard
    expect(find.byType(MainShell), findsOneWidget);
    expect(find.text('Total Balance'), findsOneWidget);

    await db.close();
  });
}
