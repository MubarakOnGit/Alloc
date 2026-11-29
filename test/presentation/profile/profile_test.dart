import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

import 'package:alloc/core/services/sync_service.dart';
import 'package:alloc/presentation/providers/auth_provider.dart';
import 'package:alloc/presentation/providers/sync_provider.dart';
import 'package:alloc/presentation/screens/settings/settings_screen.dart';

void main() {
  Widget createWidgetUnderTest({
    supa.User? user,
    ValueChanged<int>? onNavigateTo,
    bool isEmbeddedInShell = true,
  }) {
    return ProviderScope(
      overrides: [
        currentUserProvider.overrideWithValue(user),
        syncNotifierProvider.overrideWith(() => _MockSyncNotifier()),
      ],
      child: MaterialApp(
        home: ProfileScreen(
          isEmbeddedInShell: isEmbeddedInShell,
          onNavigateTo: onNavigateTo,
        ),
      ),
    );
  }

  testWidgets('ProfileScreen renders profile header, sync card and menu options', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.text('Your profile'), findsOneWidget);
    expect(find.text('Personal Account'), findsOneWidget);
    expect(find.text('Cloud account'), findsOneWidget);
    expect(find.text('Log in to account'), findsOneWidget);
    expect(find.text('Local storage'), findsOneWidget);
    expect(find.text('Categories & Allocations'), findsOneWidget);
    expect(find.text('Display currency'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Wipe data'), findsOneWidget);
  });

  testWidgets('Header displays login icon when logged out', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest(user: null));
    await tester.pumpAndSettle();

    final headerLogin = find.descendant(
      of: find.byType(Row).first,
      matching: find.byIcon(Icons.login_rounded),
    );
    expect(headerLogin, findsOneWidget);
    expect(find.byIcon(Icons.logout_rounded), findsNothing);
  });

  testWidgets('Tapping Wipe data displays confirmation dialog', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    final wipeTile = find.text('Wipe data');
    await tester.ensureVisible(wipeTile);
    await tester.tap(wipeTile);
    await tester.pumpAndSettle();

    expect(find.text('Reset All Local Data?'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Wipe Data'), findsOneWidget);

    // Tapping cancel dismisses dialog
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Reset All Local Data?'), findsNothing);
  });

  testWidgets('Standalone ProfileScreen bottom navigation calls onNavigateTo', (tester) async {
    int? navigatedIndex;
    await tester.pumpWidget(createWidgetUnderTest(
      isEmbeddedInShell: false,
      onNavigateTo: (idx) => navigatedIndex = idx,
    ));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('Buckets'), findsOneWidget);
    expect(find.text('Goals'), findsOneWidget);

    await tester.tap(find.text('Buckets'));
    await tester.pumpAndSettle();

    expect(navigatedIndex, 2);
  });
}

class _MockSyncNotifier extends SyncNotifier {
  @override
  SyncState build() {
    return const SyncState(status: SyncStatus.idle);
  }
}
