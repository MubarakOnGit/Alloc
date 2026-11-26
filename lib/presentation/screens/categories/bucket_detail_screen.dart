import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/transaction.dart';
import '../../../core/services/transaction_service.dart';
import '../../providers/category_providers.dart';
import '../../providers/dashboard_providers.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_providers.dart';
import '../../providers/transaction_providers.dart';
import '../entry/expense/expense_screen.dart';
import '../entry/transfer/transfer_screen.dart';
import '../transactions/transaction_detail_sheet.dart';

class BucketDetailScreen extends ConsumerStatefulWidget {
  final CategoryTreeNode node;
  final Color color;
  final IconData icon;
  final String subtitle;
  final int percentageBasisPoints;

  const BucketDetailScreen({
    super.key,
    required this.node,
    required this.color,
    required this.icon,
    required this.subtitle,
    required this.percentageBasisPoints,
  });

  static Route<void> route({
    required CategoryTreeNode node,
    required Color color,
    required IconData icon,
    required String subtitle,
    required int percentageBasisPoints,
  }) {
    return MaterialPageRoute(
      builder: (_) => BucketDetailScreen(
        node: node,
        color: color,
        icon: icon,
        subtitle: subtitle,
        percentageBasisPoints: percentageBasisPoints,
      ),
    );
  }

  @override
  ConsumerState<BucketDetailScreen> createState() => _BucketDetailScreenState();
}

class _BucketDetailScreenState extends ConsumerState<BucketDetailScreen> {
  static const dark = Color(0xFF101110);
  static const lime = Color(0xFFB9F36B);
  static const muted = Color(0xFF858982);
  static const bg = Color(0xFFF6F7F4);

  late String _currentName;

  @override
  void initState() {
    super.initState();
    _currentName = widget.node.entity.category.name;
  }

  String _formatCurrency(int minorUnits, String symbol) {
    final format = NumberFormat.currency(
      symbol: symbol,
      decimalDigits: 0,
    );
    return format.format(minorUnits / 100);
  }

  @override
  Widget build(BuildContext context) {
    final currencySymbol = ref.watch(primaryCurrencyProvider).value ?? '₹';
    final dashboard = ref.watch(dashboardStateProvider).value;
    final spendingMap = ref.watch(categorySpendingMapProvider).value ?? {};
    final summary = ref.watch(monthlyTransactionSummaryProvider);
    final allHistory = ref.watch(transactionHistoryProvider).value ?? [];

    final catId = widget.node.entity.category.id;
    final allNames = <String>{
      _currentName,
      ...widget.node.children.map((c) => c.entity.category.name),
    };

    // Financial calculations
    final totalBase = summary.totalIncome > 0
        ? summary.totalIncome
        : (dashboard?.totalBalance ?? 0);
    final allocatedMinor = (totalBase * widget.percentageBasisPoints) ~/ 10000;

    int spentMinor = spendingMap[catId] ?? 0;
    for (final child in widget.node.children) {
      spentMinor += spendingMap[child.entity.category.id] ?? 0;
    }

    int currentBalanceMinor = 0;
    if (dashboard != null) {
      for (final b in dashboard.categoryBalances) {
        if (b.categoryId == catId) {
          currentBalanceMinor = b.balance;
          break;
        }
      }
    }
    if (currentBalanceMinor == 0 && allocatedMinor > 0) {
      currentBalanceMinor = allocatedMinor - spentMinor;
    }

    final usedRatio = allocatedMinor > 0
        ? (spentMinor / allocatedMinor).clamp(0.0, 1.0)
        : 0.0;
    final usedPercentageStr = '${(usedRatio * 100).toStringAsFixed(0)}%';

    // Filter transactions for this bucket and any subcategories
    final bucketTransactions = allHistory.where((tx) {
      final src = tx.sourceName ?? '';
      final dst = tx.destinationName ?? '';
      return allNames.contains(src) || allNames.contains(dst);
    }).toList();

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 35),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _buildHeader(context),
                  const SizedBox(height: 28),
                  _buildBucketHeading(),
                  const SizedBox(height: 22),
                  _buildBalanceCard(
                    balanceMinor: currentBalanceMinor,
                    allocatedMinor: allocatedMinor,
                    spentMinor: spentMinor,
                    usedPercentage: usedPercentageStr,
                    currencySymbol: currencySymbol,
                  ),
                  const SizedBox(height: 18),
                  _buildQuickActions(context),
                  const SizedBox(height: 28),
                  _buildAllocationSection(
                    spentMinor: spentMinor,
                    remainingMinor: currentBalanceMinor,
                    usedRatio: usedRatio,
                    usedPercentage: usedPercentageStr,
                    currencySymbol: currencySymbol,
                  ),
                  if (widget.node.children.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    _buildSubcategoriesSection(currencySymbol),
                  ],
                  const SizedBox(height: 28),
                  _buildActivityHeader(context),
                  const SizedBox(height: 12),
                  _buildTransactionList(bucketTransactions, currencySymbol),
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
        _buildRoundButton(
          icon: Icons.arrow_back_rounded,
          onTap: () => Navigator.maybePop(context),
        ),
        const Spacer(),
        const Text(
          'BUCKET DETAILS',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w800,
            color: muted,
          ),
        ),
        const Spacer(),
        _buildRoundButton(
          icon: Icons.more_horiz_rounded,
          onTap: () => _showBucketOptionsMenu(context),
        ),
      ],
    );
  }

  Widget _buildBucketHeading() {
    final pctStr = '${(widget.percentageBasisPoints / 100).toStringAsFixed(0)}%';

    return Row(
      children: [
        Container(
          height: 54,
          width: 54,
          decoration: BoxDecoration(
            color: widget.color.withValues(alpha: 0.28),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(
            widget.icon,
            size: 27,
            color: dark,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _currentName,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: dark,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                widget.subtitle,
                style: const TextStyle(fontSize: 13, color: muted),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        _buildPercentageBadge(pctStr),
      ],
    );
  }

  Widget _buildPercentageBadge(String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF5DC),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        value,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: dark,
        ),
      ),
    );
  }

  Widget _buildBalanceCard({
    required int balanceMinor,
    required int allocatedMinor,
    required int spentMinor,
    required String usedPercentage,
    required String currencySymbol,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: dark,
        borderRadius: BorderRadius.circular(26),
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
            'AVAILABLE BALANCE',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w700,
              color: Color(0xFFB6B9B2),
            ),
          ),
          const SizedBox(height: 9),
          Text(
            _formatCurrency(balanceMinor, currencySymbol),
            style: const TextStyle(
              fontSize: 37,
              letterSpacing: -1.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 22),
          Container(height: 1, color: const Color(0xFF343832)),
          const SizedBox(height: 17),
          Row(
            children: [
              Expanded(
                child: _buildCardMetric(
                  label: 'Allocated',
                  value: _formatCurrency(allocatedMinor, currencySymbol),
                ),
              ),
              Expanded(
                child: _buildCardMetric(
                  label: 'Spent',
                  value: _formatCurrency(spentMinor, currencySymbol),
                ),
              ),
              Expanded(
                child: _buildCardMetric(
                  label: 'Used',
                  value: usedPercentage,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCardMetric({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFFB6B9B2),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _buildActionButton(
            icon: Icons.add_rounded,
            label: 'Add expense',
            filled: true,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ExpenseScreen()),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildActionButton(
            icon: Icons.swap_horiz_rounded,
            label: 'Transfer',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TransferScreen()),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        _buildSquareAction(
          icon: Icons.edit_outlined,
          onTap: () => _showRenameDialog(context),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool filled = false,
  }) {
    final background = filled ? const Color(0xFF101110) : Colors.white;
    final foreground = filled ? Colors.white : const Color(0xFF101110);

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: SizedBox(
          height: 49,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: foreground),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSquareAction({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: SizedBox(
          height: 49,
          width: 49,
          child: Icon(icon, color: const Color(0xFF101110), size: 19),
        ),
      ),
    );
  }

  Widget _buildAllocationSection({
    required int spentMinor,
    required int remainingMinor,
    required double usedRatio,
    required String usedPercentage,
    required String currencySymbol,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Spending overview',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: dark,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Your bucket usage this month',
          style: TextStyle(fontSize: 12, color: muted),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(19),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(21),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Monthly allocation',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: dark,
                      ),
                    ),
                  ),
                  Text(
                    '$usedPercentage used',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: usedRatio,
                  minHeight: 9,
                  backgroundColor: const Color(0xFFF0F1ED),
                  valueColor: AlwaysStoppedAnimation(widget.color),
                ),
              ),
              const SizedBox(height: 17),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildLegendDot(
                    color: widget.color,
                    label: 'Spent ${_formatCurrency(spentMinor, currencySymbol)}',
                  ),
                  _buildLegendDot(
                    color: const Color(0xFFD6D9D2),
                    label: 'Left ${_formatCurrency(remainingMinor, currencySymbol)}',
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegendDot({required Color color, required String label}) {
    return Row(
      children: [
        Container(
          height: 8,
          width: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF777C73),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildSubcategoriesSection(String currencySymbol) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Subcategories',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: dark),
            ),
            const Spacer(),
            GestureDetector(
              onTap: () => _showAddSubcategoryDialog(context),
              child: const Text(
                '+ Add subcategory',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: dark),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...widget.node.children.map((child) {
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFECEEE9)),
            ),
            child: Row(
              children: [
                const Icon(Icons.subdirectory_arrow_right_rounded, size: 18, color: muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    child.entity.category.name,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: dark),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildActivityHeader(BuildContext context) {
    return Row(
      children: [
        const Text(
          'Recent activity',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: dark,
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: () => Navigator.maybePop(context),
          behavior: HitTestBehavior.opaque,
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'See all',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF69705F),
                ),
              ),
              SizedBox(width: 4),
              Icon(Icons.arrow_forward_rounded, size: 14, color: muted),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionList(
    List<TransactionHistoryEntry> transactions,
    String currencySymbol,
  ) {
    if (transactions.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(21),
          border: Border.all(color: const Color(0xFFECEEE9)),
        ),
        child: const Center(
          child: Text(
            'No transactions in this bucket yet.',
            style: TextStyle(color: muted, fontSize: 13),
          ),
        ),
      );
    }

    final displayList = transactions.take(6).toList();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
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
        children: List.generate(displayList.length, (index) {
          final entry = displayList[index];
          final isIncome = entry.type == TransactionType.income;
          final isTransfer = entry.type == TransactionType.transfer;

          final timeStr = DateFormat('d MMM · hh:mm a').format(entry.date);
          final titleStr = entry.title?.trim().isNotEmpty == true
              ? entry.title!
              : (isIncome ? 'Income' : isTransfer ? 'Transfer' : (entry.destinationName ?? 'Expense'));

          String amountStr;
          if (isIncome) {
            amountStr = '+ ${_formatCurrency(entry.amountMinorUnits, currencySymbol)}';
          } else if (isTransfer) {
            amountStr = _formatCurrency(entry.amountMinorUnits, currencySymbol);
          } else {
            amountStr = '- ${_formatCurrency(entry.amountMinorUnits, currencySymbol)}';
          }

          final row = InkWell(
            onTap: () => TransactionDetailSheet.show(context, entry),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  Container(
                    height: 39,
                    width: 39,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F4EF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isIncome
                          ? Icons.account_balance_wallet_outlined
                          : isTransfer
                              ? Icons.swap_horiz_rounded
                              : Icons.shopping_basket_rounded,
                      color: const Color(0xFF42483D),
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titleStr,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF20231E),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          timeStr,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF92968F),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    amountStr,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: isIncome ? const Color(0xFF579C35) : const Color(0xFF20231E),
                    ),
                  ),
                ],
              ),
            ),
          );

          if (index == displayList.length - 1) return row;
          return Column(
            children: [
              row,
              const Divider(height: 1, color: Color(0xFFECEEE9)),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildRoundButton({
    required IconData icon,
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
          child: Icon(icon, color: dark, size: 20),
        ),
      ),
    );
  }

  void _showRenameDialog(BuildContext context) {
    final controller = TextEditingController(text: _currentName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Rename Bucket',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: dark),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(fontWeight: FontWeight.w600, color: dark),
          decoration: InputDecoration(
            hintText: 'New bucket name',
            filled: true,
            fillColor: bg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: muted, fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: dark,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () async {
              final newName = controller.text.trim();
              if (newName.isEmpty || newName == _currentName) return;
              Navigator.pop(ctx);
              try {
                await ref
                    .read(configurationServiceProvider)
                    .renameCategory(widget.node.entity.category.id, newName);
                setState(() => _currentName = newName);
                ref.invalidate(categoryTreeProvider);
                ref.invalidate(dashboardStateProvider);
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error renaming: $e'), backgroundColor: Colors.redAccent),
                  );
                }
              }
            },
            child: const Text('Rename', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showAddSubcategoryDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'New subcategory in $_currentName',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: dark),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(fontWeight: FontWeight.w600, color: dark),
          decoration: InputDecoration(
            hintText: 'Subcategory name',
            filled: true,
            fillColor: bg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: muted, fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: dark,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () async {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              Navigator.pop(ctx);
              try {
                await ref
                    .read(configurationServiceProvider)
                    .addCategory(text, parentId: widget.node.entity.category.id);
                ref.invalidate(categoryTreeProvider);
                ref.invalidate(dashboardStateProvider);
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                  );
                }
              }
            },
            child: const Text('Add', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showBucketOptionsMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit_outlined, color: dark),
                title: const Text('Rename Bucket', style: TextStyle(fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(ctx);
                  _showRenameDialog(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.add_rounded, color: dark),
                title: const Text('Add Subcategory', style: TextStyle(fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(ctx);
                  _showAddSubcategoryDialog(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                title: const Text('Delete Bucket', style: TextStyle(fontWeight: FontWeight.w700, color: Colors.redAccent)),
                subtitle: const Text('Only possible if bucket has 0 balance and no history'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    await ref
                        .read(configurationServiceProvider)
                        .deleteCategory(widget.node.entity.category.id);
                    ref.invalidate(categoryTreeProvider);
                    ref.invalidate(dashboardStateProvider);
                    if (context.mounted) Navigator.maybePop(context);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Cannot delete: $e'), backgroundColor: Colors.redAccent),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
