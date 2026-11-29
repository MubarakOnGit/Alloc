import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/onboarding_providers.dart';
import 'providers/settings_providers.dart';
import 'providers/sync_provider.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding/onboarding_intro_screen.dart';

class AllocApp extends ConsumerStatefulWidget {
  const AllocApp({super.key});

  @override
  ConsumerState<AllocApp> createState() => _AllocAppState();
}

class _AllocAppState extends ConsumerState<AllocApp> {
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onResume: () {
        // Automatically sync with cloud when user brings app to foreground
        if (ref.read(currentUserProvider) != null) {
          ref.read(syncNotifierProvider.notifier).syncNow();
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeModeAsync = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'Alloc',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeModeAsync.value ?? ThemeMode.system,
      home: ref.watch(isOnboardingCompleteProvider).when(
            data: (complete) =>
                complete ? const MainShell() : const OnboardingIntroScreen(),
            loading: () => const _SplashScreen(),
            error: (_, __) => const OnboardingIntroScreen(),
          ),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
