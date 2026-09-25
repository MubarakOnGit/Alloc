import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/repositories/category_repository.dart';
import 'onboarding_providers.dart';
import 'repository_providers.dart';

final primaryCurrencyProvider = FutureProvider<String>((ref) async {
  return ref.watch(appSettingsRepositoryProvider).getPrimaryCurrency();
});

/// Provides all categories with account info.
final allCategoriesWithAccountsProvider = FutureProvider<List<CategoryEntityWithAccount>>((ref) async {
  return ref.watch(categoryRepositoryProvider).getAllCategoriesWithAccounts();
});

class ThemeModeNotifier extends AsyncNotifier<ThemeMode> {
  @override
  Future<ThemeMode> build() async {
    final repo = ref.watch(appSettingsRepositoryProvider);
    final modeString = await repo.getThemeMode();
    return _fromString(modeString);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(appSettingsRepositoryProvider);
      await repo.setThemeMode(_toString(mode));
      return mode;
    });
  }

  ThemeMode _fromString(String mode) {
    switch (mode) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }

  String _toString(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
      default:
        return 'system';
    }
  }
}

final themeModeProvider = AsyncNotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);
