import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';

/// Shared wrapper for all onboarding steps.
/// Provides progress indicator, back button, and consistent padding.
class OnboardingShell extends StatelessWidget {
  final int currentStep; // 1-based
  final int totalSteps;
  final Widget child;
  final bool showBack;

  const OnboardingShell({
    Key? key,
    required this.currentStep,
    required this.child,
    this.totalSteps = 5,
    this.showBack = true,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.appColors.background,
      appBar: AppBar(
        backgroundColor: context.appColors.background,
        elevation: 0,
        leading: showBack
            ? IconButton(
                icon: Icon(Icons.arrow_back, color: context.appColors.textPrimary),
                onPressed: () => Navigator.of(context).pop(),
              )
            : const SizedBox.shrink(),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.p16),
            child: Center(
              child: Text(
                '$currentStep of $totalSteps',
                style: AppTypography.caption,
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: LinearProgressIndicator(
            value: currentStep / totalSteps,
            backgroundColor: context.appColors.background,
            valueColor: AlwaysStoppedAnimation<Color>(context.appColors.textPrimary),
            minHeight: 2,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.p24,
            vertical: AppSpacing.p16,
          ),
          child: child,
        ),
      ),
    );
  }
}

