import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/repositories/app_settings_repository.dart';
import '../../core/services/onboarding_service.dart';
import 'database_provider.dart';
import 'repository_providers.dart';

final appSettingsRepositoryProvider = Provider<AppSettingsRepository>((ref) {
  return AppSettingsRepository(ref.watch(databaseProvider));
});

final onboardingServiceProvider = Provider<OnboardingService>((ref) {
  return OnboardingService(
    db: ref.watch(databaseProvider),
    settingsRepo: ref.watch(appSettingsRepositoryProvider),
    categoryRepo: ref.watch(categoryRepositoryProvider),
    accountRepo: ref.watch(accountRepositoryProvider),
  );
});

/// Whether onboarding is already complete — drives the initial route.
final isOnboardingCompleteProvider = FutureProvider<bool>((ref) async {
  return ref.watch(appSettingsRepositoryProvider).isOnboardingComplete();
});
