import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/domain/money.dart';
import '../../../../core/domain/transaction.dart';
import '../../../components/app_numpad.dart';
import '../../../components/category_icon_picker.dart';
import '../../../providers/balance_providers.dart';
import '../../../providers/category_providers.dart';
import '../../../providers/financial_controller.dart';
import '../../../providers/settings_providers.dart';

class TransferScreen extends ConsumerStatefulWidget {
  final String? initialSourceAccountId;
  final String? initialDestinationAccountId;

  const TransferScreen({
    super.key,
    this.initialSourceAccountId,
    this.initialDestinationAccountId,
  });

  @override
  ConsumerState<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends ConsumerState<TransferScreen> {
  static const Color dark = Color(0xFF101110);
  static const Color lime = Color(0xFFB9F36B);
  static const Color muted = Color(0xFF858982);
  static const Color bg = Color(0xFFF6F7F4);

  String _amountString = '0';
  late final TextEditingController _amountController;
  String? _sourceAccountId;
  String? _destinationAccountId;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(text: '0');
    _sourceAccountId = widget.initialSourceAccountId;
    _destinationAccountId = widget.initialDestinationAccountId;
    _amountController.addListener(() {
      if (_amountString != _amountController.text) {
        setState(() {
          _amountString = _amountController.text.isEmpty ? '0' : _amountController.text;
        });
      }
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Money _parseAmount() {
    final text = _amountController.text.trim().replaceAll(',', '');
    if (text.isEmpty) return const Money(0);
    final parts = text.split('.');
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

  String _formatAmountDisplay() {
    if (_amountString.contains('.')) {
      final parts = _amountString.split('.');
      final intPart = int.tryParse(parts[0]) ?? 0;
      final formattedInt = NumberFormat('#,###').format(intPart);
      return '$formattedInt.${parts[1]}';
    }
    final intVal = int.tryParse(_amountString) ?? 0;
    return NumberFormat('#,###').format(intVal);
  }

  void _showAmountEditorSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 34),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Enter Transfer Amount',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: dark),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '₹ ${_formatAmountDisplay()}',
                    style: const TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1,
                      color: dark,
                    ),
                  ),
                  const SizedBox(height: 20),
                  AppNumpad(
                    textColor: dark,
                    buttonColor: const Color(0xFFF2F4EF),
                    buttonBorderColor: const Color(0xFFE2E5DC),
                    onDigitTap: (digit) {
                      setModalState(() {
                        if (_amountString == '0') {
                          _amountString = digit;
                        } else {
                          if (_amountString.contains('.')) {
                            final parts = _amountString.split('.');
                            if (parts[1].length >= 2) return;
                          }
                          if (_amountString.length > 9) return;
                          _amountString += digit;
                        }
                        _amountController.text = _amountString;
                      });
                      setState(() {});
                    },
                    onDecimalTap: () {
                      setModalState(() {
                        if (!_amountString.contains('.')) {
                          _amountString += '.';
                          _amountController.text = _amountString;
                        }
                      });
                      setState(() {});
                    },
                    onBackspaceTap: () {
                      setModalState(() {
                        if (_amountString.length > 1) {
                          _amountString = _amountString.substring(0, _amountString.length - 1);
                        } else {
                          _amountString = '0';
                        }
                        _amountController.text = _amountString;
                      });
                      setState(() {});
                    },
                    onBackspaceLongPress: () {
                      setModalState(() {
                        _amountString = '0';
                        _amountController.text = '0';
                      });
                      setState(() {});
                    },
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: dark,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Done', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _swapAccounts() {
    setState(() {
      final temp = _sourceAccountId;
      _sourceAccountId = _destinationAccountId;
      _destinationAccountId = temp;
    });
  }

  String _currencySymbol(String code) {
    switch (code.toUpperCase()) {
      case 'INR':
        return '₹';
      case 'USD':
        return '\$';
      case 'EUR':
        return '€';
      case 'GBP':
        return '£';
      case 'AED':
        return 'AED ';
      default:
        return '$code ';
    }
  }

  String _formatAmount(int minorUnits, String symbol) {
    final major = minorUnits / 100.0;
    final parts = major.toStringAsFixed(2).split('.');
    final whole = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    if (parts[1] == '00') {
      return '$symbol$whole';
    }
    return '$symbol$whole.${parts[1]}';
  }

  Color _getCategoryColor(String name) {
    return CategoryIconHelper.getCategoryColor(name);
  }

  IconData _getCategoryIcon(String name) {
    return CategoryIconHelper.getFallbackIcon(name);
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
    final accountsAsync = ref.watch(transferableAccountsProvider);
    final currencyCode = ref.watch(primaryCurrencyProvider).asData?.value ?? 'INR';
    final currencySymbol = _currencySymbol(currencyCode);
    final financialState = ref.watch(financialControllerProvider);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: accountsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Error: $err')),
          data: (accounts) {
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

            final sourceAccount = accounts.cast<TransferableEntity?>().firstWhere(
                  (a) => a?.accountId == _sourceAccountId,
                  orElse: () => accounts.isNotEmpty ? accounts.first : null,
                );
            final destAccount = accounts.cast<TransferableEntity?>().firstWhere(
                  (a) => a?.accountId == _destinationAccountId,
                  orElse: () => accounts.length > 1 ? accounts[1] : (accounts.isNotEmpty ? accounts.first : null),
                );

            final sourceBalanceAsync = _sourceAccountId != null
                ? ref.watch(accountBalanceProvider(_sourceAccountId!))
                : const AsyncValue.data(0);
            final destBalanceAsync = _destinationAccountId != null
                ? ref.watch(accountBalanceProvider(_destinationAccountId!))
                : const AsyncValue.data(0);

            final sourceBalance = sourceBalanceAsync.asData?.value ?? 0;
            final destBalance = destBalanceAsync.asData?.value ?? 0;

            final amount = _parseAmount();
            final hasSufficientBalance = sourceBalance >= amount.minorUnits;
            final isValid = amount.minorUnits > 0 &&
                _sourceAccountId != null &&
                _destinationAccountId != null &&
                _sourceAccountId != _destinationAccountId;

            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 15, 22, 35),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _header(context),
                      const SizedBox(height: 30),
                      _title(),
                      const SizedBox(height: 25),
                      _transferAmount(currencySymbol),
                      const SizedBox(height: 26),
                      _transferRoute(accounts, sourceAccount, destAccount, sourceBalance, destBalance, currencySymbol),
                      const SizedBox(height: 25),
                      _balancePreview(sourceAccount, destAccount, sourceBalance, destBalance, amount.minorUnits, currencySymbol, hasSufficientBalance),
                      const SizedBox(height: 18),
                      _transferInfo(),
                      const SizedBox(height: 25),
                      _confirmButton(isValid, financialState.isLoading),
                      const SizedBox(height: 10),
                      _cancelButton(context),
                    ]),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Row(
      children: [
        _iconButton(
          Icons.arrow_back_rounded,
          onTap: () => Navigator.maybePop(context),
        ),
        const Spacer(),
        const Text(
          'INTERNAL TRANSFER',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w800,
            color: muted,
          ),
        ),
        const Spacer(),
        _iconButton(
          Icons.more_horiz_rounded,
          onTap: () {
            _showOptionsSheet(context);
          },
        ),
      ],
    );
  }

  void _showOptionsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Transfer Options',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: dark),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.refresh_rounded, color: dark),
                  title: const Text('Reset Amount', style: TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _amountController.clear());
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.swap_vert_rounded, color: dark),
                  title: const Text('Swap Route', style: TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _swapAccounts();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _title() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Move your money',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.2,
            color: dark,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Give your buckets the balance they need.',
          style: TextStyle(fontSize: 14, color: muted),
        ),
      ],
    );
  }

  Widget _transferAmount(String currencySymbol) {
    return GestureDetector(
      onTap: () => _showAmountEditorSheet(context),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(21),
        decoration: BoxDecoration(
          color: dark,
          borderRadius: BorderRadius.circular(25),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'TRANSFER AMOUNT',
              style: TextStyle(
                color: Color(0xFFB6B9B2),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  currencySymbol,
                  style: const TextStyle(
                    color: lime,
                    fontSize: 30,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: TextField(
                    controller: _amountController,
                    keyboardType: TextInputType.none,
                    showCursor: false,
                    enableInteractiveSelection: false,
                    onTap: () => _showAmountEditorSheet(context),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 43,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.8,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(height: 1, color: const Color(0xFF343832)),
            const SizedBox(height: 13),
            const Row(
              children: [
                Icon(Icons.swap_horiz_rounded, color: lime, size: 17),
                SizedBox(width: 7),
                Text(
                  'Move funds between your buckets',
                  style: TextStyle(
                    color: Color(0xFFCED1CA),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _transferRoute(
    List<TransferableEntity> accounts,
    TransferableEntity? sourceAccount,
    TransferableEntity? destAccount,
    int sourceBalance,
    int destBalance,
    String currencySymbol,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Transfer route',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: dark,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(21),
            border: Border.all(color: const Color(0xFFECEEE9)),
          ),
          child: Column(
            children: [
              _bucketTile(
                label: 'FROM',
                selectedAccountId: _sourceAccountId,
                selectedAccount: sourceAccount,
                accounts: accounts,
                balanceText: 'Available ${_formatAmount(sourceBalance, currencySymbol)}',
                onChanged: (newId) {
                  if (newId != null) setState(() => _sourceAccountId = newId);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const SizedBox(width: 19),
                  Container(
                    height: 36,
                    width: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F3EE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.south_rounded,
                      size: 19,
                      color: dark,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Money moves from one bucket to another',
                      style: TextStyle(
                        fontSize: 10,
                        color: muted,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.swap_vert_rounded, color: dark, size: 20),
                    tooltip: 'Swap source and destination',
                    onPressed: _swapAccounts,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _bucketTile(
                label: 'TO',
                selectedAccountId: _destinationAccountId,
                selectedAccount: destAccount,
                accounts: accounts,
                balanceText: 'Available ${_formatAmount(destBalance, currencySymbol)}',
                onChanged: (newId) {
                  if (newId != null) setState(() => _destinationAccountId = newId);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bucketTile({
    required String label,
    required String? selectedAccountId,
    required TransferableEntity? selectedAccount,
    required List<TransferableEntity> accounts,
    required String balanceText,
    required ValueChanged<String?> onChanged,
  }) {
    final accountName = selectedAccount?.name ?? 'Select bucket';
    final color = _getCategoryColor(accountName);
    final fallbackIcon = _getCategoryIcon(accountName);
    final customIcons = ref.watch(categoryIconsMapProvider).value ?? {};
    final selectedRawIcon = selectedAccount?.categoryId != null ? customIcons[selectedAccount!.categoryId] : null;

    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: selectedAccountId,
        isExpanded: true,
        itemHeight: null,
        icon: const Icon(
          Icons.keyboard_arrow_down_rounded,
          color: muted,
          size: 21,
        ),
        dropdownColor: Colors.white,
        borderRadius: BorderRadius.circular(16),
        items: accounts.map((a) {
          final aColor = _getCategoryColor(a.name);
          final aFallbackIcon = _getCategoryIcon(a.name);
          final aRawIcon = a.categoryId != null ? customIcons[a.categoryId] : null;
          return DropdownMenuItem<String>(
            value: a.accountId,
            child: Row(
              children: [
                Container(
                  height: 32,
                  width: 32,
                  decoration: BoxDecoration(
                    color: aColor.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: CategoryIconHelper.buildWidget(
                    rawIcon: aRawIcon,
                    categoryName: a.name,
                    fallbackIcon: aFallbackIcon,
                    size: 16,
                    color: dark,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  a.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: dark,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
        selectedItemBuilder: (BuildContext context) {
          return accounts.map<Widget>((a) {
            return Row(
              children: [
                Container(
                  height: 43,
                  width: 43,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  alignment: Alignment.center,
                  child: CategoryIconHelper.buildWidget(
                    rawIcon: selectedRawIcon,
                    categoryName: accountName,
                    fallbackIcon: fallbackIcon,
                    size: 21,
                    color: dark,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 9,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF92968F),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        accountName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: dark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        balanceText,
                        style: const TextStyle(
                          fontSize: 10,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }).toList();
        },
        onChanged: onChanged,
      ),
    );
  }

  Widget _balancePreview(
    TransferableEntity? sourceAccount,
    TransferableEntity? destAccount,
    int sourceBalance,
    int destBalance,
    int transferMinorUnits,
    String currencySymbol,
    bool hasSufficientBalance,
  ) {
    final sName = sourceAccount?.name ?? 'Source bucket';
    final dName = destAccount?.name ?? 'Destination bucket';

    final sColor = _getCategoryColor(sName);
    final sFallbackIcon = _getCategoryIcon(sName);

    final dColor = _getCategoryColor(dName);
    final dFallbackIcon = _getCategoryIcon(dName);

    final customIcons = ref.watch(categoryIconsMapProvider).value ?? {};
    final sRawIcon = sourceAccount?.categoryId != null ? customIcons[sourceAccount!.categoryId] : null;
    final dRawIcon = destAccount?.categoryId != null ? customIcons[destAccount!.categoryId] : null;

    final sBefore = _formatAmount(sourceBalance, currencySymbol);
    final sAfter = _formatAmount(sourceBalance - transferMinorUnits, currencySymbol);
    final sChange = transferMinorUnits > 0
        ? '- ${_formatAmount(transferMinorUnits, currencySymbol)}'
        : _formatAmount(0, currencySymbol);

    final dBefore = _formatAmount(destBalance, currencySymbol);
    final dAfter = _formatAmount(destBalance + transferMinorUnits, currencySymbol);
    final dChange = transferMinorUnits > 0
        ? '+ ${_formatAmount(transferMinorUnits, currencySymbol)}'
        : _formatAmount(0, currencySymbol);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: const Color(0xFFECEEE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'BALANCE PREVIEW',
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1,
              fontWeight: FontWeight.w800,
              color: muted,
            ),
          ),
          const SizedBox(height: 17),
          _BalanceChangeRow(
            rawIcon: sRawIcon,
            fallbackIcon: sFallbackIcon,
            iconColor: sColor,
            title: sName,
            before: sBefore,
            change: sChange,
            after: sAfter,
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: Color(0xFFECEEE9)),
          const SizedBox(height: 16),
          _BalanceChangeRow(
            rawIcon: dRawIcon,
            fallbackIcon: dFallbackIcon,
            iconColor: dColor,
            title: dName,
            before: dBefore,
            change: dChange,
            after: dAfter,
          ),
          const SizedBox(height: 17),
          if (!hasSufficientBalance && transferMinorUnits > 0) ...[
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFFFDF0ED),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: const Color(0xFFF7C4B7)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded,
                      color: Color(0xFFB45B4D), size: 17),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Source bucket does not have enough balance for this transfer.',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB45B4D),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF5DC),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle_rounded,
                      color: Color(0xFF50663B), size: 17),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Total available funds remain unchanged.',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF50663B),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _transferInfo() {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, color: muted, size: 17),
        SizedBox(width: 9),
        Expanded(
          child: Text(
            'A transfer changes the balance of both buckets, but it does not count as income or an expense.',
            style: TextStyle(
              fontSize: 11,
              height: 1.5,
              color: muted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _confirmButton(bool isValid, bool isLoading) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: (isValid && !isLoading) ? _submit : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: dark,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFE0E3DD),
          disabledForegroundColor: muted,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
        ),
        child: isLoading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Confirm transfer',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(width: 9),
                  Icon(Icons.arrow_forward_rounded, size: 18),
                ],
              ),
      ),
    );
  }

  Widget _cancelButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 47,
      child: TextButton(
        onPressed: () => Navigator.maybePop(context),
        child: const Text(
          'Cancel',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: muted,
          ),
        ),
      ),
    );
  }

  Widget _iconButton(
    IconData icon, {
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: SizedBox(
          height: 42,
          width: 42,
          child: Icon(icon, size: 20, color: dark),
        ),
      ),
    );
  }
}

class _BalanceChangeRow extends StatelessWidget {
  final String? rawIcon;
  final IconData fallbackIcon;
  final Color iconColor;
  final String title;
  final String before;
  final String change;
  final String after;

  const _BalanceChangeRow({
    this.rawIcon,
    required this.fallbackIcon,
    required this.iconColor,
    required this.title,
    required this.before,
    required this.change,
    required this.after,
  });

  @override
  Widget build(BuildContext context) {
    final isPositive = change.startsWith('+');
    return Row(
      children: [
        Container(
          height: 37,
          width: 37,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.24),
            borderRadius: BorderRadius.circular(11),
          ),
          alignment: Alignment.center,
          child: CategoryIconHelper.buildWidget(
            rawIcon: rawIcon,
            categoryName: title,
            fallbackIcon: fallbackIcon,
            size: 18,
            color: const Color(0xFF252923),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF252923),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$before  →  $after',
                style: const TextStyle(
                  fontSize: 10,
                  color: Color(0xFF858982),
                ),
              ),
            ],
          ),
        ),
        Text(
          change,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: isPositive
                ? const Color(0xFF5E8840)
                : (change.startsWith('-') ? const Color(0xFFB45B4D) : const Color(0xFF858982)),
          ),
        ),
      ],
    );
  }
}

class _InputCard extends StatelessWidget {
  final String label;
  final Widget child;

  const _InputCard({
    required this.label,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFECEEE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              letterSpacing: 0.9,
              fontWeight: FontWeight.w800,
              color: Color(0xFF92968F),
            ),
          ),
          const SizedBox(height: 13),
          child,
        ],
      ),
    );
  }
}
