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
import '../../../providers/category_providers.dart';
import '../../../providers/financial_controller.dart';
import '../../../providers/settings_providers.dart';

class TransferScreen extends ConsumerStatefulWidget {
  const TransferScreen({super.key});

  @override
  ConsumerState<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends ConsumerState<TransferScreen> {
  String _amountString = '0';
  String? _sourceAccountId;
  String? _destinationAccountId;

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
    if (amount.minorUnits <= 0 || _sourceAccountId == null || _destinationAccountId == null) return;
    if (_sourceAccountId == _destinationAccountId) return;

    final now = DateTime.now();
    final tx = FinancialTransaction(
      id: const Uuid().v4(),
      amount: amount,
      date: now,
      type: TransactionType.transfer,
      title: 'Transfer',
      createdAt: now,
      updatedAt: now,
    );

    await ref.read(financialControllerProvider.notifier).transferByAccount(
          transaction: tx,
          sourceAccountId: _sourceAccountId!,
          destinationAccountId: _destinationAccountId!,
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
    final accountsAsync = ref.watch(transferableAccountsProvider);

    final amount = _parseAmount();
    final isValid = amount.minorUnits > 0 && 
                    _sourceAccountId != null && 
                    _destinationAccountId != null && 
                    _sourceAccountId != _destinationAccountId;

    final dims = context.dims;
    final currencyCode = ref.watch(primaryCurrencyProvider).asData?.value ?? 'AED';

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF93C5FD).withValues(alpha: 0.25),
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
                  Text('Transfer', style: AppTypography.title.copyWith(color: context.appColors.textPrimary)),
                  const SizedBox(width: 48), // balance space
                ],
              ),
            ),

              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: AppSpacing.p16),
                      // Accounts Selectors
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.p24),
                        child: accountsAsync.when(
                          loading: () => const Center(child: CircularProgressIndicator()),
                          error: (e, _) => Text('Error loading accounts: $e', style: AppTypography.body.copyWith(color: context.appColors.textPrimary)),
                          data: (accounts) {
                            if (accounts.isEmpty) {
                              return Text('No accounts available for transfer.', style: AppTypography.body.copyWith(color: context.appColors.textPrimary));
                            }

                            if (_sourceAccountId == null && accounts.isNotEmpty) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted && _sourceAccountId == null) {
                                  setState(() => _sourceAccountId = accounts.first.accountId);
                                }
                              });
                            }

                            if (_destinationAccountId == null && accounts.length > 1) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted && _destinationAccountId == null) {
                                  setState(() => _destinationAccountId = accounts[1].accountId);
                                }
                              });
                            } else if (_destinationAccountId == null && accounts.length == 1) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted && _destinationAccountId == null) {
                                  setState(() => _destinationAccountId = accounts.first.accountId);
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
                                      value: _sourceAccountId,
                                      isExpanded: true,
                                      icon: Icon(Icons.keyboard_arrow_down_rounded, color: context.appColors.textSecondary),
                                      dropdownColor: context.appColors.surfaceElevated,
                                      borderRadius: BorderRadius.circular(16),
                                      hint: Text('From Account', style: AppTypography.body.copyWith(color: context.appColors.textSecondary)),
                                      items: accounts.map((a) {
                                        return DropdownMenuItem(
                                          value: a.accountId,
                                          child: Text(a.name, style: AppTypography.body.copyWith(color: context.appColors.textPrimary)),
                                        );
                                      }).toList(),
                                      onChanged: (val) => setState(() => _sourceAccountId = val),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.p8),
                                Icon(Icons.arrow_downward_rounded, color: context.appColors.textSecondary, size: 20),
                                const SizedBox(height: AppSpacing.p8),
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
                                      value: _destinationAccountId,
                                      isExpanded: true,
                                      icon: Icon(Icons.keyboard_arrow_down_rounded, color: context.appColors.textSecondary),
                                      dropdownColor: context.appColors.surfaceElevated,
                                      borderRadius: BorderRadius.circular(16),
                                      hint: Text('To Account', style: AppTypography.body.copyWith(color: context.appColors.textSecondary)),
                                      items: accounts.map((a) {
                                        return DropdownMenuItem(
                                          value: a.accountId,
                                          child: Text(a.name, style: AppTypography.body.copyWith(color: context.appColors.textPrimary)),
                                        );
                                      }).toList(),
                                      onChanged: (val) => setState(() => _destinationAccountId = val),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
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
                          ? const LinearGradient(colors: [Color(0xFF93C5FD), Color(0xFF60A5FA)]) // Blue gradient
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
                                color: const Color(0xFF60A5FA).withValues(alpha: 0.4),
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
                              'Transfer',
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
