import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/app_colors.dart';
import '../providers/settings_providers.dart';

/// Renders a monetary amount from integer minor units.
/// Does NOT perform any financial logic — purely a display formatter.
class AppBalanceDisplay extends ConsumerWidget {
  final int minorUnits;
  final TextStyle? valueStyle;

  final bool useShorthand;

  const AppBalanceDisplay({
    Key? key,
    required this.minorUnits,
    this.valueStyle,
    this.useShorthand = true,
  }) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currencyAsync = ref.watch(primaryCurrencyProvider);
    final currencyCode = currencyAsync.asData?.value ?? '...';
    
    final value = minorUnits / 100.0;
    final absValue = value.abs();
    
    String formattedWhole;
    String dec = '';
    bool isShorthandActive = false;
    
    // Generate the exact string for tooltips
    final exactStrValue = absValue.toStringAsFixed(2);
    final exactParts = exactStrValue.split('.');
    final exactWhole = exactParts[0];
    final exactDec = exactParts.length > 1 ? exactParts[1] : '00';
    final reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    final exactFormattedWhole = exactWhole.replaceAllMapped(reg, (m) => '${m[1]},');
    final exactAmountString = value.isNegative 
        ? '-$exactFormattedWhole.$exactDec' 
        : '$exactFormattedWhole.$exactDec';

    if (useShorthand && absValue >= 1000000) {
      isShorthandActive = true;
      String shorthandStr;
      if (absValue >= 1000000000) {
        shorthandStr = '${(absValue / 1000000000).toStringAsFixed(2)}B';
      } else {
        shorthandStr = '${(absValue / 1000000).toStringAsFixed(2)}M';
      }
      formattedWhole = value.isNegative ? '-$shorthandStr' : shorthandStr;
    } else {
      formattedWhole = exactFormattedWhole;
      dec = exactDec;
      if (value.isNegative) {
        formattedWhole = '-$formattedWhole';
      }
    }

    final base = valueStyle ?? AppTypography.headline;

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(formattedWhole, style: base),
          if (!isShorthandActive)
            Text('.$dec',
                style: base.copyWith(color: context.appColors.textPrimary)),
          const SizedBox(width: 4),
          Text(currencyCode,
              style: base.copyWith(
                fontSize: (base.fontSize ?? 24) * 0.5,
                color: context.appColors.textPrimary,
              )),
          if (isShorthandActive) ...[
            const SizedBox(width: 6),
            Tooltip(
              message: '$exactAmountString $currencyCode',
              triggerMode: TooltipTriggerMode.tap,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 2), // Adjust baseline for icon
                child: Icon(
                  Icons.info_outline_rounded,
                  size: (base.fontSize ?? 24) * 0.6,
                  color: context.appColors.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
