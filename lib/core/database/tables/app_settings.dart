import 'package:drift/drift.dart';

/// Stores typed application configuration as key-value pairs.
/// Keys are defined in [AppSettingsKeys] — do not scatter raw strings.
@DataClassName('AppSettingEntity')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Typed keys for all application settings.
/// Never reference raw key strings outside of [AppSettingsRepository].
class AppSettingsKeys {
  const AppSettingsKeys._();

  static const String onboardingComplete = 'onboarding_complete';
  static const String primaryCurrency = 'primary_currency';
  static const String themeMode = 'theme_mode';
  static const String goalsCategoryId = 'goals_category_id';
}
