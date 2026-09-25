import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/domain/money.dart';
import '../../../../core/domain/transaction.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_dimensions.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../components/app_numpad.dart';
import '../../../providers/account_providers.dart';
import '../../../providers/financial_controller.dart';
import '../../../providers/settings_providers.dart';

class IncomeScreen extends ConsumerStatefulWidget {
  const IncomeScreen({super.key});

  @override
  ConsumerState<IncomeScreen> createState() => _IncomeScreenState();
}

class _IncomeScreenState extends ConsumerState<IncomeScreen> {
  String _amountString = '0';
  String? _selectedSourceId;

  Money _parseAmount() {
    if (_amountString.isEmpty || _amountString == '0') return const Money(0);
    final parts = _amountString.split('.');
    int major = int.tryParse(parts[0]) ?? 0;
    int minor = 0;
    if (parts.length > 1) {
      String fraction = parts[1];
      if (fraction.length == 1) fraction += '0';
      if (fraction.length > 2) fraction = fraction.substring(0, 2);
      minor = int.tryParse(fraction) ?? 0;
    }
    return Money((major * 100) + minor);
  }

  void _onDigitTap(String digit) {
    setState(() {
      if (_amountString == '0') {
        _amountString = digit;
      } else {
        // limit decimal places to 2
        if (_amountString.contains('.')) {
          final parts = _amountString.split('.');
          if (parts[1].length >= 2) return;
        }
        // max length safeguard
        if (_amountString.length > 10) return;
        _amountString += digit;
      }
    });
  }

  void _onDecimalTap() {
    setState(() {
      if (!_amountString.contains('.')) {
        _amountString += '.';
      }
    });
  }

  void _onBackspaceTap() {
    setState(() {
      if (_amountString.length > 1) {
        _amountString = _amountString.substring(0, _amountString.length - 1);
      } else {
        _amountString = '0';
      }
    });
  }

  void _onBackspaceLongPress() {
    setState(() {
      _amountString = '0';
    });
  }

  void _submit() async {
    final amount = _parseAmount();
    if (amount.minorUnits <= 0 || _selectedSourceId == null) return;

    final now = DateTime.now();
    final tx = FinancialTransaction(
      id: const Uuid().v4(),
      amount: amount,
      date: now,
      type: TransactionType.income,
      title: 'Income',
      createdAt: now,
      updatedAt: now,
    );

    await ref.read(financialControllerProvider.notifier).addIncome(
          transaction: tx,
          externalSourceAccountId: _selectedSourceId!,
        );

    final error = ref.read(financialControllerProvider).error;
    if (error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(financialControllerProvider);
    final sourcesAsync = ref.watch(externalAccountsProvider);
    final currencyCode = ref.watch(primaryCurrencyProvider).asData?.value ?? 'AED';

    // Responsive sizing
    final dims = context.dims;

    // Auto-select "General Income"
    sourcesAsync.whenData((sources) {
      if (_selectedSourceId == null && sources.isNotEmpty) {
        final defaultSource =
            sources.where((s) => s.name == 'General Income').firstOrNull ??
                sources.first;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _selectedSourceId == null) {
            setState(() => _selectedSourceId = defaultSource.id);
          }
        });
      }
    });

    final amount = _parseAmount();
    final isValid = amount.minorUnits > 0 && _selectedSourceId != null;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              context.appColors.income.withValues(alpha: 0.25),
              context.appColors.background,
            ],
            stops: const [0.0, 0.6],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.p16, vertical: dims.buttonPadding * 0.4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: Icon(Icons.close, color: context.appColors.textSecondary),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    Text('Income', style: AppTypography.title.copyWith(color: context.appColors.income)),
                    const SizedBox(width: 48),
                  ],
                ),
              ),

              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(height: dims.sectionSpacing * 0.5),
                      // Amount Display — currency inline
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.p32),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _amountString,
                                style: AppTypography.display.copyWith(
                                  fontSize: dims.amountFontSize * 1.1,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -1.0,
                                  color: _amountString == '0'
                                      ? context.appColors.textSecondary.withValues(alpha: 0.4)
                                      : context.appColors.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                currencyCode,
                                style: AppTypography.label.copyWith(
                                  fontSize: dims.amountFontSize * 0.3,
                                  color: context.appColors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: dims.sectionSpacing),
                    ],
                  ),
                ),
              ),

              // Keypad
              AppNumpad(
                onDigitTap: _onDigitTap,
                onBackspaceTap: _onBackspaceTap,
                onBackspaceLongPress: _onBackspaceLongPress,
                onDecimalTap: _onDecimalTap,
              ),

              // Submit Button
              Padding(
                padding: EdgeInsets.all(dims.buttonPadding),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: (isValid && !state.isLoading) ? _submit : null,
                    borderRadius: BorderRadius.circular(32),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: double.infinity,
                      height: 64,
                      decoration: BoxDecoration(
                        gradient: (isValid && !state.isLoading)
                            ? const LinearGradient(colors: [Color(0xFF86EFAC), Color(0xFF4ADE80)]) // Green gradient
                            : LinearGradient(colors: [
                                context.appColors.surfaceElevated,
                                context.appColors.surfaceElevated
                              ]),
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(
                          color: (isValid && !state.isLoading)
                              ? Colors.transparent
                              : context.appColors.border,
                        ),
                        boxShadow: (isValid && !state.isLoading)
                            ? [
                                BoxShadow(
                                  color: const Color(0xFF4ADE80).withValues(alpha: 0.4),
                                  blurRadius: 16,
                                  offset: const Offset(0, 8),
                                )
                              ]
                            : [],
                      ),
                      child: Center(
                        child: state.isLoading
                            ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                            : Text(
                                'Add Income',
                                style: AppTypography.bodyStrong.copyWith(
                                  color: (isValid && !state.isLoading)
                                      ? Colors.white
                                      : context.appColors.textSecondary,
                                  fontSize: 18,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
