import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/database.dart';
import '../../../../core/domain/money.dart';
import '../../../../core/domain/transaction.dart';
import '../../../../core/database/repositories/category_repository.dart';
import '../../../providers/account_providers.dart';
import '../../../providers/balance_providers.dart';
import '../../../providers/category_providers.dart';
import '../../../providers/dashboard_providers.dart';
import '../../../providers/financial_controller.dart';
import '../../../providers/settings_providers.dart';
import '../../../components/app_numpad.dart';
import '../../../components/category_icon_picker.dart';
import '../transfer/transfer_screen.dart';

class ExpenseScreen extends ConsumerStatefulWidget {
  final String? initialCategoryId;

  const ExpenseScreen({super.key, this.initialCategoryId});

  @override
  ConsumerState<ExpenseScreen> createState() => _ExpenseScreenState();
}

class _ExpenseScreenState extends ConsumerState<ExpenseScreen> {
  static const Color dark = Color(0xFF101110);
  static const Color lime = Color(0xFFB9F36B);
  static const Color lightRed = Color(0xFFFF6B6B);
  static const Color muted = Color(0xFF858982);
  static const Color bg = Color(0xFFF6F7F4);

  static const Map<String, (IconData, Color)> _bucketVisuals = {
    'necessary': (Icons.home_rounded, Color(0xFFB9F36B)),
    'savings': (Icons.account_balance_wallet_rounded, Color(0xFF9DC5FF)),
    'backup': (Icons.shield_rounded, Color(0xFFFFC58A)),
    'giving': (Icons.favorite_rounded, Color(0xFFE6A9C5)),
    'lifestyle': (Icons.spa_rounded, Color(0xFFC3B3FF)),
    'goals': (Icons.flag_rounded, Color(0xFF9DC5FF)),
    'debt': (Icons.credit_card_rounded, Color(0xFFFF9EAA)),
  };

  static const List<Color> _fallbackColors = [
    Color(0xFFB9F36B),
    Color(0xFF9DC5FF),
    Color(0xFFFFC58A),
    Color(0xFFE6A9C5),
    Color(0xFFC3B3FF),
  ];

  String _amountString = '0';
  late final TextEditingController _amountController;
  String? _selectedCategoryId;
  String? _selectedCategoryName;
  String? _selectedReasonId;
  String? _selectedReasonName;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(text: '0');
    _amountController.addListener(() {
      if (_amountString != _amountController.text) {
        setState(() {
          _amountString = _amountController.text;
        });
      }
    });

    if (widget.initialCategoryId != null) {
      _selectedCategoryId = widget.initialCategoryId;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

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

  String _formatCurrency(int minorUnits, String symbol) {
    final format = NumberFormat.currency(
      symbol: symbol,
      decimalDigits: 0,
    );
    return format.format(minorUnits / 100);
  }

  String _formatAmountDisplay() {
    if (_amountString.isEmpty || _amountString == '0') return '0';
    if (_amountString.contains('.')) {
      final parts = _amountString.split('.');
      final intPart = int.tryParse(parts[0]) ?? 0;
      final formattedInt = NumberFormat('#,###').format(intPart);
      return '$formattedInt.${parts[1]}';
    }
    final intVal = int.tryParse(_amountString) ?? 0;
    return NumberFormat('#,###').format(intVal);
  }

  (IconData, Color) _getVisuals(String name, int index) {
    return (
      CategoryIconHelper.getFallbackIcon(name),
      CategoryIconHelper.getCategoryColor(name, index),
    );
  }

  bool get _isValid =>
      _parseAmount().minorUnits > 0 &&
      _selectedCategoryId != null &&
      _selectedReasonId != null;

  Future<void> _submit() async {
    final amount = _parseAmount();
    if (!_isValid) return;

    final availableBalance =
        ref.read(categoryBalanceProvider(_selectedCategoryId!)).asData?.value ?? 0;

    // Check for overdraft before submitting
    if (amount.minorUnits > availableBalance) {
      _showOverdraftDialog(
        categoryName: _selectedCategoryName ?? 'Category',
        availableMinorUnits: availableBalance,
        requestedMinorUnits: amount.minorUnits,
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final now = DateTime.now();
      final title = (_selectedReasonName?.trim().isNotEmpty == true)
          ? _selectedReasonName!.trim()
          : (_selectedCategoryName ?? 'Expense');

      final tx = FinancialTransaction(
        id: const Uuid().v4(),
        amount: amount,
        date: now,
        type: TransactionType.expense,
        title: title,
        categoryId: _selectedCategoryId,
        createdAt: now,
        updatedAt: now,
      );

      await ref.read(financialControllerProvider.notifier).addExpense(
            transaction: tx,
            categoryId: _selectedCategoryId!,
            externalSinkAccountId: _selectedReasonId!,
          );

      final error = ref.read(financialControllerProvider).error;
      if (error != null && mounted) {
        if (error.contains('Insufficient') || error.contains('overdraft')) {
          _showOverdraftDialog(
            categoryName: _selectedCategoryName ?? 'Category',
            availableMinorUnits: availableBalance,
            requestedMinorUnits: amount.minorUnits,
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error), backgroundColor: Colors.redAccent),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Expense of ${_formatCurrency(amount.minorUnits, "₹")} recorded!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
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
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Insufficient Balance',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: dark),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              categoryName,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: dark),
            ),
            const SizedBox(height: 16),
            _buildOverdraftRow('Available', _formatCurrency(availableMinorUnits, '₹')),
            const SizedBox(height: 8),
            _buildOverdraftRow('Requested', _formatCurrency(requestedMinorUnits, '₹')),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(color: Color(0xFFECEEE9), height: 1),
            ),
            _buildOverdraftRow('Shortfall', _formatCurrency(shortfall, '₹'), isShortfall: true),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel', style: TextStyle(color: muted, fontWeight: FontWeight.w700)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: dark,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TransferScreen()),
              );
            },
            child: const Text('Transfer Money', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _buildOverdraftRow(String label, String amount, {bool isShortfall = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: isShortfall ? Colors.redAccent : muted,
            fontWeight: isShortfall ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: isShortfall ? Colors.redAccent : dark,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final currencySymbol = ref.watch(primaryCurrencyProvider).value ?? '₹';
    final categoriesAsync = ref.watch(spendableCategoriesProvider);
    final reasonsAsync = ref.watch(expenseReasonsProvider);
    final slicesAsync = ref.watch(allocationBreakdownProvider);

    // Auto-select reason ("Groceries" or "General Expense")
    reasonsAsync.whenData((reasons) {
      if (_selectedReasonId == null && reasons.isNotEmpty) {
        final defaultReason = reasons
                .where((r) =>
                    r.name.toLowerCase().contains('grocer') ||
                    r.name.toLowerCase().contains('general'))
                .firstOrNull ??
            reasons.first;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _selectedReasonId == null) {
            setState(() {
              _selectedReasonId = defaultReason.id;
              _selectedReasonName = defaultReason.name;
            });
          }
        });
      }
    });

    // Auto-select category if there is only 1 or initialCategoryId matches
    categoriesAsync.whenData((categories) {
      if (_selectedCategoryId == null && categories.isNotEmpty) {
        final target = categories.first;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _selectedCategoryId == null) {
            setState(() {
              _selectedCategoryId = target.category.id;
              _selectedCategoryName = target.category.name;
            });
          }
        });
      } else if (_selectedCategoryId != null && _selectedCategoryName == null) {
        final match = categories
            .where((c) => c.category.id == _selectedCategoryId)
            .firstOrNull;
        if (match != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _selectedCategoryName == null) {
              setState(() => _selectedCategoryName = match.category.name);
            }
          });
        }
      }
    });

    final currentAmountMinor = _parseAmount().minorUnits;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 15, 22, 35),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _buildHeader(context),
                  const SizedBox(height: 30),
                  _buildTitle(),
                  const SizedBox(height: 25),
                  _buildAmountCard(currencySymbol),
                  const SizedBox(height: 24),
                  _buildBucketHeading(),
                  const SizedBox(height: 13),
                  _buildBucketSelection(categoriesAsync, slicesAsync, currencySymbol),
                  const SizedBox(height: 20),
                  _buildExpenseReasonCard(reasonsAsync),
                  const SizedBox(height: 24),
                  _buildBalancePreview(currentAmountMinor, currencySymbol),
                  const SizedBox(height: 25),
                  _buildConfirmButton(),
                  const SizedBox(height: 10),
                  _buildCancelButton(context),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        _buildIconButton(
          Icons.arrow_back_rounded,
          onTap: () => Navigator.maybePop(context),
        ),
        const Spacer(),
        const Text(
          'NEW EXPENSE',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w800,
            color: muted,
          ),
        ),
        const Spacer(),
        _buildIconButton(
          Icons.more_horiz_rounded,
          onTap: () => _showExpenseOptions(context),
        ),
      ],
    );
  }

  Widget _buildIconButton(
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

  Widget _buildTitle() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Add expense',
          style: TextStyle(
            fontSize: 31,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.2,
            color: dark,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Keep track of where your money goes.',
          style: TextStyle(fontSize: 14, color: muted),
        ),
      ],
    );
  }

  Widget _buildAmountCard(String currencySymbol) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _showAmountEditorSheet(context),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(21),
        decoration: BoxDecoration(
          color: dark,
          borderRadius: BorderRadius.circular(25),
          boxShadow: [
            BoxShadow(
              color: dark.withValues(alpha: 0.18),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'EXPENSE AMOUNT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: Color(0xFFB6B9B2),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  currencySymbol,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w600,
                    color: lightRed,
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
                Icon(Icons.account_balance_wallet_rounded, size: 15, color: lightRed),
                SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Expense will be deducted from one bucket',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFFCED1CA),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBucketHeading() {
    return const Row(
      children: [
        Expanded(
          child: Text(
            'Choose a bucket',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: dark,
            ),
          ),
        ),
        Text(
          'Required',
          style: TextStyle(
            fontSize: 11,
            color: muted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildBucketSelection(
    AsyncValue<List<CategoryEntityWithAccount>> categoriesAsync,
    AsyncValue<List<AllocationSlice>> slicesAsync,
    String currencySymbol,
  ) {
    return categoriesAsync.when(
      data: (categories) {
        if (categories.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFECEEE9)),
            ),
            child: const Center(
              child: Text(
                'No spendable buckets configured yet.',
                style: TextStyle(color: muted, fontSize: 13),
              ),
            ),
          );
        }

        final sliceMap = <String, int>{};
        if (slicesAsync.value != null) {
          for (final s in slicesAsync.value!) {
            sliceMap[s.categoryId] = s.basisPoints;
          }
        }

        final customIcons = ref.watch(categoryIconsMapProvider).value ?? {};

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFECEEE9)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: List.generate(categories.length, (index) {
              final cat = categories[index].category;
              final (fallbackIcon, color) = _getVisuals(cat.name, index);
              final isSelected = cat.id == _selectedCategoryId;

              final bp = sliceMap[cat.id] ?? 0;
              final pctStr = bp > 0 ? '${(bp / 100).toStringAsFixed(0)}%' : '';

              final balanceAsync = ref.watch(categoryBalanceProvider(cat.id));
              final balanceMinor = balanceAsync.value ?? 0;
              final balanceStr = 'Available: ${_formatCurrency(balanceMinor, currencySymbol)}';

              final option = _BucketOption(
                rawIcon: customIcons[cat.id],
                fallbackIcon: fallbackIcon,
                name: cat.name,
                description: balanceStr,
                percentage: pctStr,
                color: color,
                selected: isSelected,
                onTap: () {
                  setState(() {
                    _selectedCategoryId = cat.id;
                    _selectedCategoryName = cat.name;
                  });
                },
              );

              if (index == categories.length - 1) return option;
              return Column(
                children: [
                  option,
                  const Divider(height: 20, color: Color(0xFFECEEE9)),
                ],
              );
            }),
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: dark)),
      error: (e, _) => Text('Error: $e', style: const TextStyle(color: Colors.redAccent)),
    );
  }

  IconData _getReasonIcon(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('grocer')) return Icons.local_grocery_store_rounded;
    if (lower.contains('dining') || lower.contains('food') || lower.contains('cafe') || lower.contains('restaurant')) return Icons.restaurant_rounded;
    if (lower.contains('transport') || lower.contains('fuel') || lower.contains('cab') || lower.contains('travel')) return Icons.directions_car_rounded;
    if (lower.contains('shop') || lower.contains('cloth')) return Icons.shopping_bag_rounded;
    if (lower.contains('bill') || lower.contains('utilit') || lower.contains('electric') || lower.contains('wifi')) return Icons.receipt_long_rounded;
    if (lower.contains('entertain') || lower.contains('movie') || lower.contains('game')) return Icons.movie_rounded;
    if (lower.contains('health') || lower.contains('medic') || lower.contains('doctor')) return Icons.medical_services_rounded;
    if (lower.contains('rent')) return Icons.home_rounded;
    return Icons.sell_rounded;
  }

  Widget _buildExpenseReasonCard(AsyncValue<List<AccountEntity>> reasonsAsync) {
    final displayName = _selectedReasonName ?? 'Select Expense Reason';
    final icon = _getReasonIcon(displayName);

    return GestureDetector(
      onTap: () => _showReasonSelectorSheet(context),
      child: _InputCard(
        label: 'EXPENSE REASON / PAYEE',
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F2ED),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 18,
                color: dark,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                displayName,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF252923),
                ),
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: Color(0xFF858982),
            ),
          ],
        ),
      ),
    );
  }

  void _showReasonSelectorSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return Consumer(
          builder: (context, ref, _) {
            final reasonsAsync = ref.watch(expenseReasonsProvider);

            return SafeArea(
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.7,
                ),
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Expense Reason / Type',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: dark,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => _showAddReasonDialog(context),
                          icon: const Icon(Icons.add_rounded, size: 18, color: dark),
                          label: const Text(
                            'Add',
                            style: TextStyle(
                              color: dark,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            backgroundColor: const Color(0xFFF0F2ED),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Flexible(
                      child: reasonsAsync.when(
                        data: (reasons) {
                          if (reasons.isEmpty) {
                            return const Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'No expense reasons yet. Tap "Add" to create one.',
                                style: TextStyle(color: muted, fontSize: 13),
                                textAlign: TextAlign.center,
                              ),
                            );
                          }
                          return ListView.separated(
                            shrinkWrap: true,
                            itemCount: reasons.length,
                            separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF1F3EE)),
                            itemBuilder: (ctx, index) {
                              final r = reasons[index];
                              final isSelected = r.id == _selectedReasonId;
                              final icon = _getReasonIcon(r.name);

                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                leading: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: isSelected ? dark : const Color(0xFFF0F2ED),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    icon,
                                    size: 20,
                                    color: isSelected ? lightRed : dark,
                                  ),
                                ),
                                title: Text(
                                  r.name,
                                  style: TextStyle(
                                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                    color: dark,
                                    fontSize: 15,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Color(0xFFC24141)),
                                      tooltip: 'Delete reason',
                                      onPressed: () async {
                                        final confirmed = await showDialog<bool>(
                                          context: context,
                                          builder: (dialogCtx) => AlertDialog(
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                            title: Text('Delete "${r.name}"?'),
                                            content: const Text(
                                              'Are you sure you want to remove this expense reason?',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(dialogCtx, false),
                                                child: const Text('Cancel', style: TextStyle(color: muted)),
                                              ),
                                              ElevatedButton(
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: Colors.redAccent,
                                                  foregroundColor: Colors.white,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius: BorderRadius.circular(12),
                                                  ),
                                                ),
                                                onPressed: () => Navigator.pop(dialogCtx, true),
                                                child: const Text('Delete'),
                                              ),
                                            ],
                                          ),
                                        );

                                        if (confirmed == true) {
                                          final success = await ref
                                              .read(expenseReasonsProvider.notifier)
                                              .deleteReason(r.id);
                                          if (!success && mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Cannot delete reason that already has recorded transactions.',
                                                ),
                                                behavior: SnackBarBehavior.floating,
                                              ),
                                            );
                                          } else if (mounted && _selectedReasonId == r.id) {
                                            setState(() {
                                              _selectedReasonId = null;
                                              _selectedReasonName = null;
                                            });
                                          }
                                        }
                                      },
                                    ),
                                    if (isSelected)
                                      const Icon(Icons.check_circle_rounded, color: Color(0xFF42552E), size: 22)
                                    else
                                      const SizedBox(width: 22),
                                  ],
                                ),
                                onTap: () {
                                  setState(() {
                                    _selectedReasonId = r.id;
                                    _selectedReasonName = r.name;
                                  });
                                  Navigator.pop(sheetCtx);
                                },
                              );
                            },
                          );
                        },
                        loading: () => const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator(color: dark)),
                        ),
                        error: (e, _) => Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text('Error: $e', style: const TextStyle(color: Colors.redAccent)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showAddReasonDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Add Expense Reason', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            hintText: 'e.g. Coffee, Fuel, Subscription',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: muted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: dark,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                final newReason = await ref.read(expenseReasonsProvider.notifier).addReason(name);
                if (mounted) {
                  setState(() {
                    _selectedReasonId = newReason.id;
                    _selectedReasonName = newReason.name;
                  });
                }
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Widget _buildBalancePreview(int expenseMinor, String currencySymbol) {
    int currentBalanceMinor = 0;
    if (_selectedCategoryId != null) {
      currentBalanceMinor =
          ref.watch(categoryBalanceProvider(_selectedCategoryId!)).value ?? 0;
    }

    final remainingMinor = currentBalanceMinor - expenseMinor;
    final isNegative = remainingMinor < 0;

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: isNegative ? const Color(0xFFFFEEEE) : const Color(0xFFEAF5DC),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: isNegative ? Colors.red.shade200 : const Color(0xFFD3E2C4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isNegative ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
                size: 18,
                color: isNegative ? Colors.redAccent : const Color(0xFF50663B),
              ),
              const SizedBox(width: 8),
              Text(
                'BALANCE PREVIEW',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                  color: isNegative ? Colors.redAccent : const Color(0xFF50663B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Current balance',
                style: TextStyle(fontSize: 12, color: Color(0xFF68765A)),
              ),
              Text(
                _formatCurrency(currentBalanceMinor, currencySymbol),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: dark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'This expense',
                style: TextStyle(fontSize: 12, color: Color(0xFF68765A)),
              ),
              Text(
                '- ${_formatCurrency(expenseMinor, currencySymbol)}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFB45B4D),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(
              color: isNegative ? Colors.red.shade200 : const Color(0xFFD3E2C4),
              height: 1,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Remaining after expense',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isNegative ? Colors.redAccent : const Color(0xFF50663B),
                ),
              ),
              Text(
                _formatCurrency(remainingMinor, currencySymbol),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: isNegative ? Colors.redAccent : dark,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: (_isValid && !_isSubmitting) ? _submit : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: dark,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFDCDFD8),
          disabledForegroundColor: Colors.white70,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
        ),
        child: _isSubmitting
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Confirm expense',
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

  Widget _buildCancelButton(BuildContext context) {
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
                    'Enter Expense Amount',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: dark),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      const Text(
                        '₹ ',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                          color: lightRed,
                        ),
                      ),
                      Text(
                        _formatAmountDisplay(),
                        style: const TextStyle(
                          fontSize: 38,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1,
                          color: dark,
                        ),
                      ),
                    ],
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

  void _showExpenseOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.refresh_rounded, color: dark),
                title: const Text('Reset Amount', style: TextStyle(fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _amountString = '0';
                    _amountController.text = '0';
                  });
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BucketOption extends StatelessWidget {
  final String? rawIcon;
  final IconData fallbackIcon;
  final String name;
  final String description;
  final String percentage;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _BucketOption({
    this.rawIcon,
    required this.fallbackIcon,
    required this.name,
    required this.description,
    required this.percentage,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              height: 39,
              width: 39,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.23),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: CategoryIconHelper.buildWidget(
                rawIcon: rawIcon,
                categoryName: name,
                fallbackIcon: fallbackIcon,
                size: 19,
                color: const Color(0xFF252923),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF252923),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF858982),
                    ),
                  ),
                ],
              ),
            ),
            if (percentage.isNotEmpty) ...[
              Text(
                percentage,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF858982),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected
                  ? const Color(0xFF729A4B)
                  : const Color(0xFFD0D3CC),
              size: 21,
            ),
          ],
        ),
      ),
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
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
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
