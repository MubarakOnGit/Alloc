import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../components/app_button.dart';
import '../../providers/onboarding_controller.dart';
import 'onboarding_shell.dart';
import 'onboarding_allocation_screen.dart';

class OnboardingCategoriesScreen extends ConsumerStatefulWidget {
  const OnboardingCategoriesScreen({Key? key}) : super(key: key);

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const OnboardingCategoriesScreen());

  @override
  ConsumerState<OnboardingCategoriesScreen> createState() =>
      _OnboardingCategoriesScreenState();
}

class _OnboardingCategoriesScreenState
    extends ConsumerState<OnboardingCategoriesScreen> {
  @override
  void initState() {
    super.initState();
    // Bootstrap then load — idempotent
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final ctrl = ref.read(onboardingControllerProvider.notifier);
      await ctrl.bootstrapDefaultCategories();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(onboardingControllerProvider);
    final ctrl = ref.read(onboardingControllerProvider.notifier);
    final spendable =
        state.categories.where((c) => c.isSpendable).toList();

    return OnboardingShell(
      currentStep: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.p32),
          Text('Categories', style: AppTypography.headline),
          const SizedBox(height: AppSpacing.p8),
          Text(
            'These are your spending buckets. Each will hold its own balance.',
            style: AppTypography.body.copyWith(color: context.appColors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.p24),
          if (state.isLoading)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else
            Expanded(
              child: ListView.separated(
                itemCount: spendable.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, color: context.appColors.border),
                itemBuilder: (context, i) {
                  final cat = spendable[i];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(cat.category.name,
                        style: AppTypography.bodyStrong),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Rename
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          color: context.appColors.textPrimary,
                          onPressed: () =>
                              _showRenameDialog(context, ctrl, cat.category.id,
                                  cat.category.name),
                        ),
                        // Delete (only safe if no history)
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 20),
                          color: context.appColors.textPrimary,
                          onPressed: spendable.length > 1
                              ? () => _confirmDelete(
                                  context, ctrl, cat.category.id, cat.category.name)
                              : null,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          // Add category
          TextButton.icon(
            icon:
                Icon(Icons.add, color: context.appColors.textPrimary, size: 20),
            label: Text('Add category',
                style: AppTypography.label
                    .copyWith(color: context.appColors.textPrimary)),
            onPressed: () => _showAddDialog(context, ctrl),
          ),
          if (state.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.p8),
              child: Text(state.errorMessage!,
                  style:
                      AppTypography.caption.copyWith(color: context.appColors.textPrimary)),
            ),
          const SizedBox(height: AppSpacing.p8),
          AppButton(
            label: 'Continue',
            onPressed: spendable.isNotEmpty
                ? () => Navigator.of(context)
                    .push(OnboardingAllocationScreen.route())
                : null,
          ),
          const SizedBox(height: AppSpacing.p16),
        ],
      ),
    );
  }

  Future<void> _showAddDialog(
      BuildContext context, OnboardingController ctrl) async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('New Category', style: AppTypography.title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Category name'),
          textCapitalization: TextCapitalization.words,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel',
                  style: AppTypography.label
                      .copyWith(color: context.appColors.textPrimary))),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await ctrl.addCategory(controller.text);
            },
            child: Text('Add',
                style: AppTypography.label
                    .copyWith(color: context.appColors.textPrimary)),
          ),
        ],
      ),
    );
  }

  Future<void> _showRenameDialog(BuildContext context,
      OnboardingController ctrl, String id, String current) async {
    final controller = TextEditingController(text: current);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Rename Category', style: AppTypography.title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'New name'),
          textCapitalization: TextCapitalization.words,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel',
                  style: AppTypography.label
                      .copyWith(color: context.appColors.textPrimary))),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await ctrl.renameCategory(id, controller.text);
            },
            child: Text('Save',
                style: AppTypography.label
                    .copyWith(color: context.appColors.textPrimary)),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, OnboardingController ctrl,
      String id, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "$name"?', style: AppTypography.title),
        content: Text(
          'This category will be removed. You cannot undo this during onboarding.',
          style:
              AppTypography.body.copyWith(color: context.appColors.textPrimary),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Delete',
                style:
                    AppTypography.label.copyWith(color: context.appColors.textPrimary)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ctrl.deleteCategory(id);
    }
  }
}

