import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:alloc/core/database/database.dart';
import 'package:alloc/core/database/repositories/app_settings_repository.dart';
import 'package:alloc/core/database/repositories/category_repository.dart';
import 'package:alloc/core/database/repositories/account_repository.dart';
import 'package:alloc/core/services/onboarding_service.dart';
import 'package:alloc/core/domain/errors.dart';

void main() {
  late AppDatabase db;
  late AppSettingsRepository settingsRepo;
  late CategoryRepository categoryRepo;
  late AccountRepository accountRepo;
  late OnboardingService service;

  setUp(() {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));
    settingsRepo = AppSettingsRepository(db);
    categoryRepo = CategoryRepository(db);
    accountRepo = AccountRepository(db);
    service = OnboardingService(
      db: db,
      settingsRepo: settingsRepo,
      categoryRepo: categoryRepo,
      accountRepo: accountRepo,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('OnboardingService', () {
    test('bootstrapDefaultCategories is idempotent', () async {
      await service.bootstrapDefaultCategories();
      final first = await categoryRepo.getAllCategories();
      expect(first.length, 6);

      await service.bootstrapDefaultCategories();
      final second = await categoryRepo.getAllCategories();
      expect(second.length, 6);
      expect(second.map((c) => c.id).toSet(), first.map((c) => c.id).toSet());
    });

    test('saveAllocationConfig rejects total < 10000', () async {
      await service.bootstrapDefaultCategories();
      final cats = await categoryRepo.getAllCategories();
      final entries = [
        OnboardingAllocationEntry(categoryId: cats[0].id, basisPoints: 5000, sortOrder: 0),
        OnboardingAllocationEntry(categoryId: cats[1].id, basisPoints: 4999, sortOrder: 1),
      ];
      
      expect(
        () => service.saveAllocationConfig(entries),
        throwsA(isA<InvalidAllocationException>()),
      );
    });

    test('saveAllocationConfig rejects total > 10000', () async {
      await service.bootstrapDefaultCategories();
      final cats = await categoryRepo.getAllCategories();
      final entries = [
        OnboardingAllocationEntry(categoryId: cats[0].id, basisPoints: 5000, sortOrder: 0),
        OnboardingAllocationEntry(categoryId: cats[1].id, basisPoints: 5001, sortOrder: 1),
      ];

      expect(
        () => service.saveAllocationConfig(entries),
        throwsA(isA<InvalidAllocationException>()),
      );
    });

    test('saveAllocationConfig accepts exactly 10000', () async {
      await service.bootstrapDefaultCategories();
      final cats = await categoryRepo.getAllCategories();
      final entries = [
        OnboardingAllocationEntry(categoryId: cats[0].id, basisPoints: 5000, sortOrder: 0),
        OnboardingAllocationEntry(categoryId: cats[1].id, basisPoints: 5000, sortOrder: 1),
      ];

      await service.saveAllocationConfig(entries);
      
      final configs = await db.select(db.allocationConfigs).get();
      expect(configs.length, 1);
    });

    test('completeOnboarding fails if configuration is invalid', () async {
      expect(
        () => service.completeOnboarding(),
        throwsA(isA<InvalidAllocationException>()),
      );
    });

    test('completeOnboarding atomically persists state', () async {
      await service.bootstrapDefaultCategories();
      final cats = await categoryRepo.getAllCategories();
      final entries = [
        OnboardingAllocationEntry(categoryId: cats[0].id, basisPoints: 10000, sortOrder: 0),
      ];
      await service.saveAllocationConfig(entries);
      
      await service.completeOnboarding();
      expect(await settingsRepo.isOnboardingComplete(), true);
    });

    test('resetToDefaults wipes data and re-seeds default buckets and allocations', () async {
      await service.resetToDefaults(primaryCurrency: 'INR');

      final categories = await categoryRepo.getAllCategories();
      expect(categories.length, 6);
      expect(categories.map((c) => c.name), containsAll(['Necessary', 'Savings', 'Backup', 'Give', 'Entertainment', 'Goals']));

      final configs = await db.select(db.allocationConfigs).get();
      expect(configs.length, 1);

      final rules = await db.select(db.allocationRules).get();
      expect(rules.length, 6);
      final totalBp = rules.fold(0, (sum, r) => sum + r.percentageBasisPoints);
      expect(totalBp, 10000);

      final currency = await settingsRepo.getPrimaryCurrency();
      expect(currency, 'INR');
    });
  });
}
