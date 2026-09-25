import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/domain/money.dart';
import '../../../../core/domain/transaction.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_dimensions.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../components/app_balance_display.dart';
import '../../../components/app_numpad.dart';
import '../../../providers/account_providers.dart';
import '../../../providers/balance_providers.dart';
import '../../../providers/category_providers.dart';
import '../../../providers/financial_controller.dart';
import '../../../providers/settings_providers.dart';


class ExpenseScreen extends ConsumerStatefulWidget {
  const ExpenseScreen({super.key});

  @override
  ConsumerState<ExpenseScreen> createState() => _ExpenseScreenState();
}

class _ExpenseScreenState extends ConsumerState<ExpenseScreen> {
  String _amountString = '0';
  String? _selectedCategoryId;
  String? _selectedCategoryName;
  String? _selectedDestinationId;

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
        if (_amountString.contains('.')) {
          final parts = _amountString.split('.');
          if (parts[1].length >= 2) return;
        }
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
    if (amount.minorUnits <= 0 || _selectedCategoryId == null || _selectedDestinationId == null) return;

    final now = DateTime.now();
    final tx = FinancialTransaction(
      id: const Uuid().v4(),
      amount: amount,
      date: now,
      type: TransactionType.expense,
      title: 'Expense',
      createdAt: now,
      updatedAt: now,
    );

    await ref.read(financialControllerProvider.notifier).addExpense(
          transaction: tx,
          categoryId: _selectedCategoryId!,
          externalSinkAccountId: _selectedDestinationId!,
        );

    final error = ref.read(financialControllerProvider).error;
    if (error != null && mounted) {
      if (error.toLowerCase().contains('insufficient')) {
        final availableBalance =
            ref.read(categoryBalanceProvider(_selectedCategoryId!)).asData?.value ?? 0;
        if (mounted) {
          _showOverdraftDialog(
            categoryName: _selectedCategoryName ?? 'Category',
            availableMinorUnits: availableBalance,
            requestedMinorUnits: amount.minorUnits,
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      }
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _showOverdraftDialog({
    required String categoryName,
    required int availableMinorUnits,
    required int requestedMinorUnits,
  }) {
    final shortfall = requestedMinorUnits - availableMinorUnits;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: context.appColors.textPrimary, size: 20),
            const SizedBox(width: AppSpacing.p8),
            Expanded(
              child: Text('Insufficient Balance', style: AppTypography.title),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(categoryName, style: AppTypography.bodyStrong.copyWith(color: context.appColors.textPrimary)),
            const SizedBox(height: AppSpacing.p16),
            _BalanceRow(label: 'Available', minorUnits: availableMinorUnits, color: context.appColors.textPrimary),
            const SizedBox(height: AppSpacing.p8),
            _BalanceRow(label: 'Requested', minorUnits: requestedMinorUnits, color: context.appColors.textPrimary),
            Divider(height: 24, color: context.appColors.textPrimary),
            _BalanceRow(label: 'Shortfall', minorUnits: shortfall, color: context.appColors.textPrimary),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(financialControllerProvider);
    final categoriesAsync = ref.watch(spendableCategoriesProvider);
    final destinationsAsync = ref.watch(externalAccountsProvider);

    // Auto-select "General Expense"
    destinationsAsync.whenData((accounts) {
      if (_selectedDestinationId == null && accounts.isNotEmpty) {
        final defaultDest =
            accounts.where((a) => a.name == 'General Expense').firstOrNull ??
                accounts.first;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _selectedDestinationId == null) {
            setState(() => _selectedDestinationId = defaultDest.id);
          }
        });
      }
    });

    final balanceAsync = _selectedCategoryId != null
        ? ref.watch(categoryBalanceProvider(_selectedCategoryId!))
        : null;

    final amount = _parseAmount();
    final isValid = amount.minorUnits > 0 &&
        _selectedCategoryId != null &&
        _selectedDestinationId != null;

    // Responsive sizing
    final dims = context.dims;
    final currencyCode = ref.watch(primaryCurrencyProvider).asData?.value ?? 'AED';

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              context.appColors.expense.withValues(alpha: 0.25),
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
                    Text('Expense', style: AppTypography.title.copyWith(color: context.appColors.expense)),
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
                      // Category Selector
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.p24),
                        child: categoriesAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('Error loading categories', style: AppTypography.body),
                  data: (categories) {
                    if (categories.isEmpty) return const SizedBox.shrink();

                    if (_selectedCategoryId == null) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && _selectedCategoryId == null) {
                          setState(() {
                            _selectedCategoryId = categories.first.category.id;
                            _selectedCategoryName = categories.first.category.name;
                          });
                        }
                      });
                    }

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.p24, vertical: AppSpacing.p4),
                          decoration: BoxDecoration(
                            color: Theme.of(context).brightness == Brightness.dark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                            borderRadius: BorderRadius.circular(100),
                            border: Border.all(
                              color: Theme.of(context).brightness == Brightness.dark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.05),
                              width: 1,
                            ),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedCategoryId,
                              isExpanded: true,
                              icon: Icon(Icons.keyboard_arrow_down_rounded, color: context.appColors.textSecondary),
                              dropdownColor: context.appColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(16),
                              hint: Text('Select Category', style: AppTypography.body.copyWith(color: context.appColors.textSecondary)),
                              items: categories.map((c) {
                                return DropdownMenuItem(
                                  value: c.category.id,
                                  child: Text(c.category.name, style: AppTypography.body.copyWith(color: context.appColors.textPrimary)),
                                );
                              }).toList(),
                              onChanged: (val) {
                                final selected = categories.where((c) => c.category.id == val).firstOrNull;
                                setState(() {
                                  _selectedCategoryId = val;
                                  _selectedCategoryName = selected?.category.name;
                                });
                              },
                            ),
                          ),
                        ),
                        if (balanceAsync != null)
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.p8),
                            child: balanceAsync.when(
                              data: (balance) => Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('Available: ', style: AppTypography.caption.copyWith(color: context.appColors.textSecondary)),
                                  AppBalanceDisplay(
                                    minorUnits: balance,
                                    valueStyle: AppTypography.caption.copyWith(
                                      color: balance >= amount.minorUnits
                                          ? context.appColors.textPrimary
                                          : context.appColors.error,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              loading: () => const SizedBox.shrink(),
                              error: (_, __) => const SizedBox.shrink(),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.p8),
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
                      SizedBox(height: dims.sectionSpacing * 0.5),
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
                            ? const LinearGradient(colors: [Color(0xFFF9A8D4), Color(0xFFF472B6)]) // Pink to Rose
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
                                  color: const Color(0xFFF472B6).withValues(alpha: 0.4),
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
                                'Add Expense',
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

class _BalanceRow extends StatelessWidget {
  final String label;
  final int minorUnits;
  final Color color;

  const _BalanceRow({
    required this.label,
    required this.minorUnits,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTypography.body.copyWith(color: color)),
        AppBalanceDisplay(
          minorUnits: minorUnits,
          valueStyle: AppTypography.bodyStrong.copyWith(color: color),
        ),
      ],
    );
  }
}
