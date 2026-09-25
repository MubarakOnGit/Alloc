import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/app_dimensions.dart';

class AppNumpad extends StatelessWidget {
  final ValueChanged<String> onDigitTap;
  final VoidCallback onBackspaceTap;
  final VoidCallback? onBackspaceLongPress;
  final VoidCallback onDecimalTap;

  const AppNumpad({
    super.key,
    required this.onDigitTap,
    required this.onBackspaceTap,
    this.onBackspaceLongPress,
    required this.onDecimalTap,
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
            _NumpadButton(content: '.', onTap: onDecimalTap, dims: dims),
            _NumpadButton(content: '0', onTap: () => onDigitTap('0'), dims: dims),
            _NumpadButton(
              icon: Icons.backspace_outlined,
              onTap: onBackspaceTap,
              onLongPress: onBackspaceLongPress,
              dims: dims,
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
        return _NumpadButton(content: d, onTap: () => onDigitTap(d), dims: dims);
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

  const _NumpadButton({
    this.content,
    this.icon,
    required this.onTap,
    this.onLongPress,
    required this.dims,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(24),
        splashColor: context.appColors.textPrimary.withValues(alpha: 0.1),
        highlightColor: context.appColors.textPrimary.withValues(alpha: 0.05),
        child: Container(
          width: 80,
          height: dims.numpadButtonHeight,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05),
              width: 1,
            ),
          ),
          child: content != null
              ? Text(
                  content!,
                  style: AppTypography.display.copyWith(
                    fontSize: dims.numpadFontSize,
                    fontWeight: FontWeight.w500,
                    color: context.appColors.textPrimary,
                  ),
                )
              : Icon(
                  icon,
                  size: dims.numpadFontSize * 0.8,
                  color: context.appColors.textPrimary,
                ),
        ),
      ),
    );
  }
}
