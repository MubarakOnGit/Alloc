import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/app_dimensions.dart';

class AppNumpad extends StatelessWidget {
  final ValueChanged<String> onDigitTap;
  final VoidCallback onBackspaceTap;
  final VoidCallback? onBackspaceLongPress;
  final VoidCallback onDecimalTap;
  final Color? textColor;
  final Color? buttonColor;
  final Color? buttonBorderColor;

  const AppNumpad({
    super.key,
    required this.onDigitTap,
    required this.onBackspaceTap,
    this.onBackspaceLongPress,
    required this.onDecimalTap,
    this.textColor,
    this.buttonColor,
    this.buttonBorderColor,
  });

  @override
  Widget build(BuildContext context) {
    final dims = context.dims;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildRow(context, ['1', '2', '3'], dims),
        SizedBox(height: dims.numpadRowSpacing),
        _buildRow(context, ['4', '5', '6'], dims),
        SizedBox(height: dims.numpadRowSpacing),
        _buildRow(context, ['7', '8', '9'], dims),
        SizedBox(height: dims.numpadRowSpacing),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _NumpadButton(
              content: '.',
              onTap: onDecimalTap,
              dims: dims,
              textColor: textColor,
              buttonColor: buttonColor,
              buttonBorderColor: buttonBorderColor,
            ),
            _NumpadButton(
              content: '0',
              onTap: () => onDigitTap('0'),
              dims: dims,
              textColor: textColor,
              buttonColor: buttonColor,
              buttonBorderColor: buttonBorderColor,
            ),
            _NumpadButton(
              icon: Icons.backspace_outlined,
              onTap: onBackspaceTap,
              onLongPress: onBackspaceLongPress,
              dims: dims,
              textColor: textColor,
              buttonColor: buttonColor,
              buttonBorderColor: buttonBorderColor,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRow(BuildContext context, List<String> digits, AppDimensions dims) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits.map((d) {
        return _NumpadButton(
          content: d,
          onTap: () => onDigitTap(d),
          dims: dims,
          textColor: textColor,
          buttonColor: buttonColor,
          buttonBorderColor: buttonBorderColor,
        );
      }).toList(),
    );
  }
}

class _NumpadButton extends StatelessWidget {
  final String? content;
  final IconData? icon;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final AppDimensions dims;
  final Color? textColor;
  final Color? buttonColor;
  final Color? buttonBorderColor;

  const _NumpadButton({
    this.content,
    this.icon,
    required this.onTap,
    this.onLongPress,
    required this.dims,
    this.textColor,
    this.buttonColor,
    this.buttonBorderColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveTextColor = textColor ??
        (isDark ? context.appColors.textPrimary : const Color(0xFF101110));
    final effectiveButtonColor = buttonColor ??
        (isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF4F5F1));
    final effectiveBorderColor = buttonBorderColor ??
        (isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE5E7E0));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(24),
        splashColor: effectiveTextColor.withValues(alpha: 0.1),
        highlightColor: effectiveTextColor.withValues(alpha: 0.05),
        child: Container(
          width: 80,
          height: dims.numpadButtonHeight,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: effectiveButtonColor,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: effectiveBorderColor,
              width: 1.2,
            ),
          ),
          child: content != null
              ? Text(
                  content!,
                  style: AppTypography.display.copyWith(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: effectiveTextColor,
                  ),
                )
              : Icon(
                  icon,
                  size: 22,
                  color: effectiveTextColor,
                ),
        ),
      ),
    );
  }
}
