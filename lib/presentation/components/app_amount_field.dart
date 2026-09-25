import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/domain/money.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/app_spacing.dart';

class AppAmountField extends StatefulWidget {
  final ValueChanged<Money?> onChanged;
  final String? initialValue;

  const AppAmountField({
    Key? key,
    required this.onChanged,
    this.initialValue,
  }) : super(key: key);

  @override
  State<AppAmountField> createState() => _AppAmountFieldState();
}

class _AppAmountFieldState extends State<AppAmountField> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
    _controller.addListener(_validate);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _validate() {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() => _error = null);
      widget.onChanged(null);
      return;
    }

    final val = double.tryParse(text);
    if (val == null) {
      setState(() => _error = 'Invalid amount');
      widget.onChanged(null);
      return;
    }

    if (val <= 0) {
      setState(() => _error = 'Amount must be greater than zero');
      widget.onChanged(null);
      return;
    }

    setState(() => _error = null);
    
    // Parse into Money (avoiding floating point precision issues)
    // The easiest way is to split by decimal point
    final parts = text.split('.');
    int major = int.tryParse(parts[0]) ?? 0;
    int minor = 0;
    if (parts.length > 1) {
      String fraction = parts[1];
      if (fraction.length == 1) fraction += '0';
      if (fraction.length > 2) fraction = fraction.substring(0, 2);
      minor = int.tryParse(fraction) ?? 0;
    }
    
    final minorUnits = (major * 100) + minor;
    widget.onChanged(Money(minorUnits));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.p16, vertical: AppSpacing.p4),
          decoration: BoxDecoration(
            color: context.appColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _error == null ? context.appColors.border : context.appColors.error,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Text(
                'AED', // TODO: Make currency dynamic based on settings
                style: AppTypography.body.copyWith(
                  color: context.appColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: AppSpacing.p12),
              Expanded(
                child: TextField(
                  controller: _controller,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                  ],
                  style: AppTypography.title.copyWith(fontSize: 24),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText: '0.00',
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 16),
            child: Text(
              _error!,
              style: AppTypography.body.copyWith(color: context.appColors.textPrimary, fontSize: 12),
            ),
          ),
      ],
    );
  }
}
