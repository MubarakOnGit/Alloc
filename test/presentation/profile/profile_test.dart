import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:alloc/core/services/sync_service.dart';
import 'package:alloc/presentation/providers/auth_provider.dart';
import 'package:alloc/presentation/providers/sync_provider.dart';
import 'package:alloc/presentation/screens/settings/settings_screen.dart';

void main() {
  Widget createWidgetUnderTest() {
    return ProviderScope(
      overrides: [
        currentUserProvider.overrideWithValue(null),
        syncNotifierProvider.overrideWith(() => _MockSyncNotifier()),
      ],
      child: const MaterialApp(
        home: ProfileScreen(isEmbeddedInShell: true),
      ),
    );
  }

  testWidgets('ProfileScreen renders profile header, sync card and menu options', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.text('Your profile'), findsOneWidget);
    expect(find.text('Personal Account'), findsOneWidget);
    expect(find.text('Cloud sync'), findsOneWidget);
    expect(find.text('Local storage'), findsOneWidget);
    expect(find.text('Categories & Allocations'), findsOneWidget);
    expect(find.text('Display currency'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Wipe all local data'), findsOneWidget);
  });
}

class _MockSyncNotifier extends SyncNotifier {
  @override
  SyncState build() {
    return const SyncState(status: SyncStatus.idle);
  }
}

