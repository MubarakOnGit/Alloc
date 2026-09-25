import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../components/app_button.dart';
import '../../providers/onboarding_controller.dart';
import 'onboarding_shell.dart';
import 'onboarding_categories_screen.dart';

class OnboardingCurrencyScreen extends ConsumerWidget {
  const OnboardingCurrencyScreen({Key? key}) : super(key: key);

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const OnboardingCurrencyScreen());

  // Supported currencies — extensible without changing any financial logic.
  static const _currencies = [
    _CurrencyOption('AED', 'UAE Dirham', 'د.إ'),
    _CurrencyOption('USD', 'US Dollar', '\$'),
    _CurrencyOption('EUR', 'Euro', '€'),
    _CurrencyOption('GBP', 'British Pound', '£'),
    _CurrencyOption('SAR', 'Saudi Riyal', '﷼'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(onboardingControllerProvider);
    final ctrl = ref.read(onboardingControllerProvider.notifier);

    return OnboardingShell(
      currentStep: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.p32),
          Text('Currency', style: AppTypography.headline),
          const SizedBox(height: AppSpacing.p8),
          Text(
            'Choose the currency you\'ll use throughout Alloc.',
            style: AppTypography.body.copyWith(color: context.appColors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.p32),
          Expanded(
            child: ListView.separated(
              itemCount: _currencies.length,
              separatorBuilder: (_, __) =>
                  Divider(height: 1, color: context.appColors.border),
              itemBuilder: (context, i) {
                final cur = _currencies[i];
                final selected = state.currency == cur.code;
                return InkWell(
                  onTap: () => ctrl.selectCurrency(cur.code),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.p16,
                    ),
                    child: Row(
                      children: [
                        Text(cur.symbol,
                            style: AppTypography.title
                                .copyWith(color: context.appColors.textPrimary)),
                        const SizedBox(width: AppSpacing.p16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(cur.code, style: AppTypography.bodyStrong),
                              Text(cur.name,
                                  style: AppTypography.caption),
                            ],
                          ),
                        ),
                        if (selected)
                          Icon(Icons.check,
                              color: context.appColors.textPrimary, size: 20),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (state.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.p8),
              child: Text(state.errorMessage!,
                  style:
                      AppTypography.caption.copyWith(color: context.appColors.textPrimary)),
            ),
          AppButton(
            label: 'Continue',
            onPressed: () {
              Navigator.of(context).push(OnboardingCategoriesScreen.route());
            },
          ),
          const SizedBox(height: AppSpacing.p16),
        ],
      ),
    );
  }
}

class _CurrencyOption {
  final String code;
  final String name;
  final String symbol;
  const _CurrencyOption(this.code, this.name, this.symbol);
}

