import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/repositories/category_repository.dart';
import '../../core/services/onboarding_service.dart';
import 'onboarding_providers.dart';

// ─── State ───────────────────────────────────────────────────────────────────

class OnboardingState {
  final String currency;
  final List<CategoryEntityWithAccount> categories;
  /// key: categoryId, value: basisPoints (0–10000)
  final Map<String, int> allocationBasisPoints;
  final bool isLoading;
  final String? errorMessage;

  const OnboardingState({
    this.currency = 'AED',
    this.categories = const [],
    this.allocationBasisPoints = const {},
    this.isLoading = false,
    this.errorMessage,
  });

  int get totalBasisPoints =>
      allocationBasisPoints.values.fold(0, (sum, v) => sum + v);

  bool get isAllocationValid => totalBasisPoints == 10000;

  OnboardingState copyWith({
    String? currency,
    List<CategoryEntityWithAccount>? categories,
    Map<String, int>? allocationBasisPoints,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OnboardingState(
      currency: currency ?? this.currency,
      categories: categories ?? this.categories,
      allocationBasisPoints:
          allocationBasisPoints ?? this.allocationBasisPoints,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

// ─── Controller (Riverpod 3.x Notifier) ──────────────────────────────────────

class OnboardingController extends Notifier<OnboardingState> {
  @override
  OnboardingState build() => const OnboardingState();

  OnboardingService get _service => ref.read(onboardingServiceProvider);

  /// Loads persisted categories into state.
  Future<void> loadCategories() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final cats =
          await _service.categoryRepo.getAllCategoriesWithAccounts();
      final allocMap = _buildDefaultAllocation(cats);
      state = state.copyWith(
        isLoading: false,
        categories: cats,
        allocationBasisPoints: allocMap,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: _format(e));
    }
  }

  Map<String, int> _buildDefaultAllocation(
      List<CategoryEntityWithAccount> cats) {
    final defaults = [4000, 4000, 1000, 500, 500, 0];
    final spendable = cats.where((c) => c.isSpendable).toList();
    final map = <String, int>{};
    for (int i = 0; i < spendable.length; i++) {
      map[spendable[i].category.id] =
          i < defaults.length ? defaults[i] : 0;
    }
    return map;
  }

  // ─── Step 2: Currency ───────────────────────────────────────────────────

  Future<void> selectCurrency(String currencyCode) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _service.saveCurrency(currencyCode);
      state = state.copyWith(isLoading: false, currency: currencyCode);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: _format(e));
    }
  }

  // ─── Step 3: Categories ─────────────────────────────────────────────────

  Future<void> bootstrapDefaultCategories() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _service.bootstrapDefaultCategories();
      await loadCategories();
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: _format(e));
    }
  }

  Future<void> addCategory(String name) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _service.createCategory(name);
      await loadCategories();
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: _format(e));
    }
  }

  Future<void> renameCategory(String categoryId, String newName) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _service.renameCategory(categoryId, newName);
      await loadCategories();
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: _format(e));
    }
  }

  Future<void> deleteCategory(String categoryId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _service.deleteCategory(categoryId);
      final newMap = Map<String, int>.from(state.allocationBasisPoints)
        ..remove(categoryId);
      await loadCategories();
      state = state.copyWith(allocationBasisPoints: newMap);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: _format(e));
    }
  }

  // ─── Step 4: Allocation ─────────────────────────────────────────────────

  void setAllocationBasisPoints(String categoryId, int basisPoints) {
    final updated = Map<String, int>.from(state.allocationBasisPoints);
    updated[categoryId] = basisPoints.clamp(0, 10000);
    state = state.copyWith(allocationBasisPoints: updated, clearError: true);
  }

  Future<bool> saveAllocationConfig() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final entries = state.allocationBasisPoints.entries
          .map((e) => OnboardingAllocationEntry(
                categoryId: e.key,
                basisPoints: e.value,
                sortOrder: state.categories
                    .indexWhere((c) => c.category.id == e.key),
              ))
          .toList();
      await _service.saveAllocationConfig(entries);
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: _format(e));
      return false;
    }
  }

  // ─── Step 5: Complete ───────────────────────────────────────────────────

  Future<bool> completeOnboarding() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _service.completeOnboarding();
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: _format(e));
      return false;
    }
  }

  // ─── Helpers ────────────────────────────────────────────────────────────

  String _format(Object e) {
    final msg = e.toString();
    for (final prefix in [
      'InvalidAllocationException: ',
      'InvalidCategoryException: ',
      'ArgumentError: ',
    ]) {
      if (msg.contains(prefix)) return msg.split(prefix).last;
    }
    return msg;
  }
}

final onboardingControllerProvider =
    NotifierProvider<OnboardingController, OnboardingState>(
  OnboardingController.new,
);
