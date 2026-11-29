import 'package:drift/drift.dart';
import '../database.dart';
import '../tables/app_settings.dart';

/// Repository for typed application settings.
/// UI code should never reference [AppSettingsKeys] strings directly.
class AppSettingsRepository {
  final AppDatabase db;

  AppSettingsRepository(this.db);

  Future<bool> isOnboardingComplete() async {
    final row = await _get(AppSettingsKeys.onboardingComplete);
    return row?.value == 'true';
  }

  Future<void> setOnboardingComplete(bool value) async {
    await _set(AppSettingsKeys.onboardingComplete, value ? 'true' : 'false');
  }

  Future<String> getPrimaryCurrency() async {
    final row = await _get(AppSettingsKeys.primaryCurrency);
    return row?.value ?? 'AED';
  }

  Future<void> setPrimaryCurrency(String currencyCode) async {
    if (currencyCode.trim().isEmpty) {
      throw ArgumentError('Currency code must not be empty');
    }
    await _set(AppSettingsKeys.primaryCurrency, currencyCode.trim().toUpperCase());
  }

  Future<String> getThemeMode() async {
    final row = await _get(AppSettingsKeys.themeMode);
    return row?.value ?? 'system';
  }

  Future<void> setThemeMode(String themeMode) async {
    if (!['system', 'light', 'dark'].contains(themeMode)) {
      throw ArgumentError('Invalid theme mode');
    }
    await _set(AppSettingsKeys.themeMode, themeMode);
  }

  Future<String?> getGoalsCategoryId() async {
    final row = await _get(AppSettingsKeys.goalsCategoryId);
    return row?.value;
  }

  Future<void> setGoalsCategoryId(String categoryId) async {
    if (categoryId.trim().isEmpty) {
      throw ArgumentError('Category ID must not be empty');
    }
    await _set(AppSettingsKeys.goalsCategoryId, categoryId.trim());
  }

  Future<String?> getCategoryIcon(String categoryId) async {
    final row = await _get('cat_icon_$categoryId');
    return row?.value;
  }

  Future<void> setCategoryIcon(String categoryId, String iconValue) async {
    await _set('cat_icon_$categoryId', iconValue);
  }

  Future<Map<String, String>> getAllCategoryIcons() async {
    final rows = await (db.select(db.appSettings)..where((s) => s.key.like('cat_icon_%'))).get();
    final map = <String, String>{};
    for (final r in rows) {
      map[r.key.replaceFirst('cat_icon_', '')] = r.value;
    }
    return map;
  }

  Future<AppSettingEntity?> _get(String key) async {
    return (db.select(db.appSettings)..where((s) => s.key.equals(key))).getSingleOrNull();
  }

  Future<void> _set(String key, String value) async {
    await db.into(db.appSettings).insertOnConflictUpdate(
      AppSettingsCompanion.insert(key: key, value: value),
    );
  }
}
