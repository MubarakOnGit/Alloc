import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:alloc/core/domain/goal.dart';
import 'package:alloc/core/domain/money.dart';
import 'package:alloc/core/services/goal_service.dart';
import 'package:alloc/presentation/providers/goal_providers.dart';
import 'package:alloc/presentation/providers/settings_providers.dart';
import 'package:alloc/presentation/providers/transaction_providers.dart';
import 'package:alloc/presentation/screens/goals/goal_detail_screen.dart';
import 'package:alloc/presentation/screens/goals/goals_screen.dart';

void main() {
  Widget createWidgetUnderTest({
    List<GoalProgress> goals = const [],
    int unallocated = 0,
  }) {
    return ProviderScope(
      overrides: [
        goalsProgressProvider.overrideWith((ref) => Stream.value(goals)),
        unallocatedGoalsBalanceProvider.overrideWith((ref) => Stream.value(unallocated)),
        transactionHistoryProvider.overrideWith((ref) => Stream.value([])),
        primaryCurrencyProvider.overrideWith((ref) async => 'INR'),
      ],
      child: const MaterialApp(
        home: GoalsScreen(isEmbeddedInShell: true),
      ),
    );
  }

  testWidgets('GoalsScreen renders empty state when no goals exist', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest(goals: [], unallocated: 0));
    await tester.pumpAndSettle();

    expect(find.text('Your goals'), findsWidgets);
    expect(find.text('No goals yet'), findsOneWidget);
    expect(find.text('TOTAL GOAL SAVINGS'), findsOneWidget);
    expect(find.text('Create a goal'), findsOneWidget);
  });

  testWidgets('GoalsScreen renders goals when present', (tester) async {
    final mockGoals = [
      GoalProgress(
        goal: Goal(
          id: 'goal-1',
          accountId: 'acc-1',
          name: 'India trip',
          allocationBasisPoints: 6400,
          targetAmount: const Money(5000000), // 50,000
          deadline: DateTime(2027, 1, 15),
        ),
        currentBalanceMinorUnits: 3200000, // 32,000
      ),
      GoalProgress(
        goal: Goal(
          id: 'goal-2',
          accountId: 'acc-2',
          name: 'New MacBook',
          allocationBasisPoints: 3600,
          targetAmount: const Money(12000000), // 120,000
          deadline: DateTime(2027, 4, 30),
        ),
        currentBalanceMinorUnits: 4500000, // 45,000
      ),
    ];

    await tester.pumpWidget(createWidgetUnderTest(goals: mockGoals, unallocated: 500000));
    await tester.pumpAndSettle();

    expect(find.text('India trip'), findsOneWidget);
    expect(find.text('New MacBook'), findsOneWidget);
    expect(find.text('2 active goals'), findsOneWidget);
    expect(find.text('Allocation: 64%'), findsOneWidget);
    expect(find.text('Allocation: 36%'), findsOneWidget);
    expect(find.text('Goal Reserve'), findsOneWidget);
  });

  testWidgets('Tapping goal card navigates to GoalDetailScreen', (tester) async {
    final mockGoal = Goal(
      id: 'goal-1',
      accountId: 'acc-1',
      name: 'India trip',
      allocationBasisPoints: 10000,
      targetAmount: const Money(5000000), // 50,000
      deadline: DateTime(2027, 1, 15),
    );
    final mockGoals = [
      GoalProgress(
        goal: mockGoal,
        currentBalanceMinorUnits: 3200000, // 32,000
      ),
    ];

    await tester.pumpWidget(createWidgetUnderTest(goals: mockGoals, unallocated: 0));
    await tester.pumpAndSettle();

    // Tap on the goal card
    await tester.tap(find.text('India trip'));
    await tester.pumpAndSettle();

    expect(find.byType(GoalDetailScreen), findsOneWidget);
    expect(find.text('GOAL DETAILS'), findsOneWidget);
    expect(find.text('TOTAL SAVED'), findsOneWidget);
    expect(find.text('Goal allocation'), findsOneWidget);
    expect(find.text('Edit goal'), findsOneWidget);
    expect(find.text('Add funds'), findsOneWidget);
  });
}
