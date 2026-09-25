import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../components/app_button.dart';
import '../../providers/onboarding_controller.dart';
import '../../providers/onboarding_providers.dart';
import '../dashboard/dashboard_screen.dart';
import 'onboarding_shell.dart';

class OnboardingReadyScreen extends ConsumerWidget {
  const OnboardingReadyScreen({Key? key}) : super(key: key);

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const OnboardingReadyScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(onboardingControllerProvider);
    final ctrl = ref.read(onboardingControllerProvider.notifier);
    final spendable =
        state.categories.where((c) => c.isSpendable).toList();

    return OnboardingShell(
      currentStep: 5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.p32),
          Text('You\'re ready.', style: AppTypography.headline),
          const SizedBox(height: AppSpacing.p8),
          Text(
            'Here\'s how your income will be distributed:',
            style: AppTypography.body.copyWith(color: context.appColors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.p32),
          // Currency
          _SummaryRow(
            label: 'Currency',
            value: state.currency,
          ),
          Divider(height: AppSpacing.p32, color: context.appColors.textPrimary),
          // Allocation summary
          ...spendable.map((cat) {
            final bp = state.allocationBasisPoints[cat.category.id] ?? 0;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.p16),
              child: _SummaryRow(
                label: cat.category.name,
                value: '${bp ~/ 100}%',
              ),
            );
          }),
          const Spacer(),
          if (state.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.p8),
              child: Text(state.errorMessage!,
                  style:
                      AppTypography.caption.copyWith(color: context.appColors.textPrimary)),
            ),
          AppButton(
            label: 'Start using Alloc',
            isLoading: state.isLoading,
            onPressed: () async {
              final done = await ctrl.completeOnboarding();
              if (done && context.mounted) {
                // Invalidate so the root widget reroutes to Dashboard
                ref.invalidate(isOnboardingCompleteProvider);
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const DashboardScreen()),
                  (route) => false,
                );
              }
            },
          ),
          const SizedBox(height: AppSpacing.p16),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTypography.body),
        Text(value,
            style: AppTypography.bodyStrong
                .copyWith(color: context.appColors.textPrimary)),
      ],
    );
  }
}

