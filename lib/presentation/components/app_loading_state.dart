import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

class AppLoadingState extends StatelessWidget {
  const AppLoadingState({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.p24),
        child: CircularProgressIndicator(
          color: context.appColors.textPrimary,
        ),
      ),
    );
  }
}
