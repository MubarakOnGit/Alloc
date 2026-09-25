import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../components/app_button.dart';
import '../../providers/onboarding_controller.dart';
import 'onboarding_shell.dart';
import 'onboarding_ready_screen.dart';

class OnboardingAllocationScreen extends ConsumerWidget {
  const OnboardingAllocationScreen({Key? key}) : super(key: key);

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const OnboardingAllocationScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(onboardingControllerProvider);
    final ctrl = ref.read(onboardingControllerProvider.notifier);
    final spendable =
        state.categories.where((c) => c.isSpendable).toList();

    final total = state.totalBasisPoints;
    final isValid = state.isAllocationValid; // true iff total == 10000
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Semantic colors: green = valid, red = invalid
    final statusColor = isValid
        ? context.appColors.income  // teal-green
        : context.appColors.expense; // coral-red

    // Convert basis points to display percentage string (e.g. 5000 → "50")
    String bpToDisplay(int bp) => (bp ~/ 100).toString();

    return OnboardingShell(
      currentStep: 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.p32),
          Text('Allocation', style: AppTypography.headline),
          const SizedBox(height: AppSpacing.p8),
          Text(
            'Set what percentage of income goes to each category.',
            style: AppTypography.body
                .copyWith(color: context.appColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.p24),

          // ── Total allocation indicator ──────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.p16, vertical: AppSpacing.p16),
            decoration: BoxDecoration(
              color: isDark
                  ? context.appColors.surfaceElevated
                  : context.appColors.surface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMedium),
              border: Border.all(
                color: statusColor.withValues(alpha: 0.35),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: statusColor.withValues(alpha: isDark ? 0.15 : 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                // Large percentage number — visually prominent
                Text(
                  '${total ~/ 100}%',
                  style: AppTypography.headline.copyWith(
                    color: statusColor,
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                  ),
                ),
                const SizedBox(width: AppSpacing.p12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Total allocation',
                        style: AppTypography.caption.copyWith(
                            color: context.appColors.textSecondary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isValid
                            ? 'Allocation complete ✓'
                            : 'Must equal exactly 100%',
                        style: AppTypography.bodyStrong.copyWith(
                          color: statusColor,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  isValid
                      ? Icons.check_circle_rounded
                      : Icons.error_outline_rounded,
                  size: 22,
                  color: statusColor,
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.p16),

          // ── Category rows ───────────────────────────────────────────────
          Expanded(
            child: ListView.separated(
              itemCount: spendable.length,
              separatorBuilder: (_, __) =>
                  Divider(height: 1, color: context.appColors.border),
              itemBuilder: (context, i) {
                final cat = spendable[i];
                final currentBp =
                    state.allocationBasisPoints[cat.category.id] ?? 0;

                return Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: AppSpacing.p12),
                  child: Row(
                    children: [
                      Expanded(
                          child: Text(cat.category.name,
                              style: AppTypography.body.copyWith(
                                  color: context.appColors.textPrimary))),
                      SizedBox(
                        width: 80,
                        child: TextField(
                          key: ValueKey(cat.category.id),
                          controller: TextEditingController(
                              text: bpToDisplay(currentBp)),
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: AppTypography.bodyStrong.copyWith(
                              color: context.appColors.textPrimary),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(3),
                          ],
                          decoration: InputDecoration(
                            suffixText: '%',
                            suffixStyle: AppTypography.body
                                .copyWith(color: context.appColors.textSecondary),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.p8,
                                vertical: AppSpacing.p8),
                            filled: true,
                            fillColor: context.appColors.surfaceElevated,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                  color: context.appColors.border, width: 1),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                  color: context.appColors.border, width: 1),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                  color: context.appColors.primaryAction,
                                  width: 1.5),
                            ),
                          ),
                          onChanged: (val) {
                            final pct = int.tryParse(val) ?? 0;
                            ctrl.setAllocationBasisPoints(
                                cat.category.id, pct * 100);
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          if (state.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.p8),
              child: Text(state.errorMessage!,
                  style: AppTypography.caption
                      .copyWith(color: context.appColors.expense)),
            ),

          AppButton(
            label: 'Continue',
            onPressed: isValid
                ? () async {
                    final saved = await ctrl.saveAllocationConfig();
                    if (saved && context.mounted) {
                      Navigator.of(context)
                          .push(OnboardingReadyScreen.route());
                    }
                  }
                : null,
          ),
          const SizedBox(height: AppSpacing.p16),
        ],
      ),
    );
  }
}
