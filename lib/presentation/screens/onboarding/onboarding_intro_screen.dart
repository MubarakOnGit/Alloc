import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../components/app_button.dart';
import 'onboarding_shell.dart';
import 'onboarding_currency_screen.dart';

class OnboardingIntroScreen extends StatelessWidget {
  const OnboardingIntroScreen({Key? key}) : super(key: key);

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const OnboardingIntroScreen());

  @override
  Widget build(BuildContext context) {
    return OnboardingShell(
      currentStep: 1,
      showBack: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Spacer(flex: 2),
          Text(
            'Alloc',
            style: AppTypography.display.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -2.0,
            ),
          ),
          const SizedBox(height: AppSpacing.p16),
          Text(
            'Give Every Dirham a Job.',
            style: AppTypography.headline.copyWith(
              color: context.appColors.textPrimary,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: AppSpacing.p32),
          Text(
            'When money comes in, Alloc immediately distributes it across your categories — '
            'according to rules you define once.',
            style: AppTypography.body.copyWith(
              color: context.appColors.textPrimary,
              height: 1.6,
            ),
          ),
          const Spacer(flex: 3),
          AppButton(
            label: 'Continue',
            onPressed: () {
              Navigator.of(context).push(OnboardingCurrencyScreen.route());
            },
          ),
          const SizedBox(height: AppSpacing.p16),
        ],
      ),
    );
  }
}

