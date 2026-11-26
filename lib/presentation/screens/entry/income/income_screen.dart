import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/domain/money.dart';
import '../../../../core/domain/transaction.dart';
import '../../../providers/account_providers.dart';
import '../../../providers/dashboard_providers.dart';
import '../../../providers/financial_controller.dart';
import '../../../providers/settings_providers.dart';
import '../../../components/app_numpad.dart';

class IncomeScreen extends ConsumerStatefulWidget {
  const IncomeScreen({super.key});

  @override
  ConsumerState<IncomeScreen> createState() => _IncomeScreenState();
}

class _IncomeScreenState extends ConsumerState<IncomeScreen> {
  static const Color dark = Color(0xFF101110);
  static const Color lime = Color(0xFFB9F36B);
  static const Color muted = Color(0xFF858982);
  static const Color bg = Color(0xFFF6F7F4);

  static const Map<String, (IconData, Color)> _bucketVisuals = {
    'necessary': (Icons.home_rounded, Color(0xFFB9F36B)),
    'savings': (Icons.savings_rounded, Color(0xFF9DC5FF)),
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
  String? _selectedSourceId;
  String? _selectedSourceName;
  DateTime _selectedDate = DateTime.now();
  final TextEditingController _noteController = TextEditingController();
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
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  bool get _isValid => _parseAmount().minorUnits > 0 && _selectedSourceId != null;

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
    final key = name.toLowerCase().trim();
    if (_bucketVisuals.containsKey(key)) {
      return _bucketVisuals[key]!;
    }
    for (final entry in _bucketVisuals.entries) {
      if (key.contains(entry.key)) {
        return entry.value;
      }
    }
    final color = _fallbackColors[index % _fallbackColors.length];
    return (Icons.account_balance_wallet_rounded, color);
  }

  Future<void> _submit() async {
    final amount = _parseAmount();
    if (amount.minorUnits <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter an income amount greater than 0'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (_selectedSourceId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an income source'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final now = DateTime.now();
      final txDate = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        now.hour,
        now.minute,
        now.second,
      );

      final title = _noteController.text.trim().isNotEmpty
          ? _noteController.text.trim()
          : (_selectedSourceName ?? 'Income');

      final tx = FinancialTransaction(
        id: const Uuid().v4(),
        amount: amount,
        date: txDate,
        type: TransactionType.income,
        title: title,
        createdAt: now,
        updatedAt: now,
      );

      await ref.read(financialControllerProvider.notifier).addIncome(
            transaction: tx,
            externalSourceAccountId: _selectedSourceId!,
          );

      final error = ref.read(financialControllerProvider).error;
      if (error != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error), backgroundColor: Colors.redAccent),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Income of ${_formatCurrency(amount.minorUnits, "₹")} recorded and allocated!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencySymbol = ref.watch(primaryCurrencyProvider).value ?? '₹';
    final sourcesAsync = ref.watch(externalAccountsProvider);
    final slicesAsync = ref.watch(allocationBreakdownProvider);

    // Auto-select initial source if not set
    sourcesAsync.whenData((sources) {
      if (_selectedSourceId == null && sources.isNotEmpty) {
        final defaultSource = sources
                .where((s) =>
                    s.name.toLowerCase().contains('salary') ||
                    s.name.toLowerCase().contains('general'))
                .firstOrNull ??
            sources.first;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _selectedSourceId == null) {
            setState(() {
              _selectedSourceId = defaultSource.id;
              _selectedSourceName = defaultSource.name;
            });
          }
        });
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
                  _buildAmountSection(currencySymbol),
                  const SizedBox(height: 24),
                  _buildIncomeSourceCard(sourcesAsync),
                  const SizedBox(height: 16),
                  _buildDateSection(context),
                  const SizedBox(height: 16),
                  _buildNoteSection(),
                  const SizedBox(height: 29),
                  _buildAllocationHeader(),
                  const SizedBox(height: 14),
                  _buildAllocationCard(slicesAsync, currentAmountMinor, currencySymbol),
                  const SizedBox(height: 20),
                  _buildInfoBanner(),
                  const SizedBox(height: 25),
                  _buildConfirmButton(),
                  const SizedBox(height: 12),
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
          'NEW INCOME',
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
          onTap: () => _showIncomeOptions(context),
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
          'Add income',
          style: TextStyle(
            fontSize: 31,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.2,
            color: dark,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Give your new money a purpose.',
          style: TextStyle(fontSize: 14, color: muted),
        ),
      ],
    );
  }

  Widget _buildAmountSection(String currencySymbol) {
    return GestureDetector(
      onTap: () => _showAmountEditorSheet(context),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 23),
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
            Row(
              children: [
                const Text(
                  'INCOME AMOUNT',
                  style: TextStyle(
                    color: Color(0xFFB6B9B2),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit_outlined, size: 12, color: Colors.white70),
                      SizedBox(width: 4),
                      Text('Edit', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 19),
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
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
                Icon(Icons.auto_awesome_rounded, color: lime, size: 15),
                SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Your income will be allocated automatically',
                    style: TextStyle(
                      color: Color(0xFFCED1CA),
                      fontSize: 11,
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

  Widget _buildIncomeSourceCard(AsyncValue<List<dynamic>> sourcesAsync) {
    final displayName = _selectedSourceName ?? 'Monthly salary';

    return GestureDetector(
      onTap: () => _showSourceSelectorSheet(context, sourcesAsync),
      child: _InputCard(
        label: 'INCOME SOURCE',
        child: Row(
          children: [
            const Icon(
              Icons.work_outline_rounded,
              size: 19,
              color: Color(0xFF74796F),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                displayName,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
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

  Widget _buildDateSection(BuildContext context) {
    final dateStr = DateFormat('d MMMM yyyy').format(_selectedDate);

    return GestureDetector(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _selectedDate,
          firstDate: DateTime(2020),
          lastDate: DateTime(2035),
        );
        if (picked != null) {
          setState(() => _selectedDate = picked);
        }
      },
      child: _InputCard(
        label: 'DATE RECEIVED',
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              size: 18,
              color: Color(0xFF74796F),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                dateStr,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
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

  Widget _buildNoteSection() {
    return _InputCard(
      label: 'NOTE (OPTIONAL)',
      child: Row(
        children: [
          const Icon(
            Icons.notes_rounded,
            size: 19,
            color: Color(0xFF74796F),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: TextField(
              controller: _noteController,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF252923),
              ),
              decoration: const InputDecoration(
                hintText: 'Add a description...',
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF9A9E97),
                  fontWeight: FontWeight.normal,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAllocationHeader() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Allocation preview',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: dark,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF5DC),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text(
            '100% allocated',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: Color(0xFF42552E),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAllocationCard(
    AsyncValue<List<AllocationSlice>> slicesAsync,
    int amountMinor,
    String currencySymbol,
  ) {
    return slicesAsync.when(
      data: (slices) {
        if (slices.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFECEEE9)),
            ),
            child: const Center(
              child: Text(
                'No allocation rules configured yet.\nConfigure buckets in the Buckets screen.',
                style: TextStyle(color: muted, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        return Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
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
            children: List.generate(slices.length, (index) {
              final slice = slices[index];
              final (icon, color) = _getVisuals(slice.categoryName, index);

              final pctStr = '${(slice.basisPoints / 100).toStringAsFixed(0)}%';
              final sliceMinor = (amountMinor * slice.basisPoints) ~/ 10000;
              final amountStr = _formatCurrency(sliceMinor, currencySymbol);

              final row = _AllocationRow(
                icon: icon,
                name: slice.categoryName,
                percentage: pctStr,
                amount: amountStr,
                color: color,
              );

              if (index == slices.length - 1) return row;
              return Padding(
                padding: const EdgeInsets.only(bottom: 19),
                child: row,
              );
            }),
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: dark)),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  Widget _buildInfoBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF5DC),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded,
              color: Color(0xFF50663B), size: 19),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Your allocation percentages come from your bucket settings. You can change them in Manage Buckets.',
              style: TextStyle(
                fontSize: 11,
                height: 1.5,
                color: Color(0xFF50663B),
              ),
            ),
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
                    'Confirm income',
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

  // ─── Modal Sheets ─────────────────────────────────────────────────────────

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
                    'Enter Income Amount',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: dark),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '₹ ${_formatAmountDisplay()}',
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1,
                      color: dark,
                    ),
                  ),
                  const SizedBox(height: 20),
                  AppNumpad(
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

  void _showSourceSelectorSheet(BuildContext context, AsyncValue<List<dynamic>> sourcesAsync) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Text(
                    'Select Income Source',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: dark),
                  ),
                ),
                const SizedBox(height: 10),
                sourcesAsync.when(
                  data: (sources) {
                    if (sources.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No external source accounts found.', style: TextStyle(color: muted)),
                      );
                    }
                    return Column(
                      children: sources.map((s) {
                        final isSelected = s.id == _selectedSourceId;
                        return ListTile(
                          leading: const Icon(Icons.work_outline_rounded, color: dark),
                          title: Text(
                            s.name,
                            style: TextStyle(
                              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                              color: dark,
                            ),
                          ),
                          trailing: isSelected ? const Icon(Icons.check_circle_rounded, color: lime) : null,
                          onTap: () {
                            setState(() {
                              _selectedSourceId = s.id;
                              _selectedSourceName = s.name;
                            });
                            Navigator.pop(ctx);
                          },
                        );
                      }).toList(),
                    );
                  },
                  loading: () => const Center(child: CircularProgressIndicator(color: dark)),
                  error: (e, _) => Text('Error: $e'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showIncomeOptions(BuildContext context) {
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
                  setState(() => _amountString = '0');
                },
              ),
              ListTile(
                leading: const Icon(Icons.today_rounded, color: dark),
                title: const Text('Set Date to Today', style: TextStyle(fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _selectedDate = DateTime.now());
                },
              ),
            ],
          ),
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

class _AllocationRow extends StatelessWidget {
  final IconData icon;
  final String name;
  final String percentage;
  final String amount;
  final Color color;

  const _AllocationRow({
    required this.icon,
    required this.name,
    required this.percentage,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          height: 39,
          width: 39,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.23),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: const Color(0xFF252923)),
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
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Text(
                percentage,
                style: const TextStyle(
                  fontSize: 10,
                  color: Color(0xFF858982),
                ),
              ),
            ],
          ),
        ),
        Text(
          amount,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: Color(0xFF20231E),
          ),
        ),
      ],
    );
  }
}
