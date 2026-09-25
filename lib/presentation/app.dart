import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/app_theme.dart';
import 'providers/onboarding_providers.dart';
import 'providers/settings_providers.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'screens/onboarding/onboarding_intro_screen.dart';

class AllocApp extends ConsumerWidget {
  const AllocApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeModeAsync = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'Alloc',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeModeAsync.value ?? ThemeMode.system,
      home: ref.watch(isOnboardingCompleteProvider).when(
            data: (complete) =>
                complete ? const DashboardScreen() : const OnboardingIntroScreen(),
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
