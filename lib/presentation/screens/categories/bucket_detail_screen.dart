import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/transaction.dart';
import '../../../core/services/transaction_service.dart';
import '../../components/category_icon_picker.dart';
import '../../providers/category_providers.dart';
import '../../providers/dashboard_providers.dart';
import '../../providers/database_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_providers.dart';
import '../../providers/transaction_providers.dart';
import '../entry/expense/expense_screen.dart';
import '../entry/transfer/transfer_screen.dart';
import '../transactions/transaction_detail_sheet.dart';
import 'safe_delete_category_modal.dart';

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
  static const muted = Color(0xFF858982);
  static const bg = Color(0xFFF6F7F4);

  late String _currentName;

  CategoryTreeNode get liveNode =>
      ref.read(bucketNodeProvider(widget.node.entity.category.id)) ?? widget.node;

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
    // Dynamically watch the live node from provider for immediate reactivity
    final liveNode = ref.watch(bucketNodeProvider(catId)) ?? widget.node;
    final children = liveNode.children;

    final allNames = <String>{
      _currentName,
      ...children.map((c) => c.entity.category.name),
    };

    // Financial calculations
    final totalBase = summary.totalIncome > 0
        ? summary.totalIncome
        : (dashboard?.totalBalance ?? 0);
    final allocatedMinor = (totalBase * widget.percentageBasisPoints) ~/ 10000;

    final spentMinor = spendingMap[catId] ?? 0;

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

    final customIcons = ref.watch(categoryIconsMapProvider).value ?? {};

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
                  _buildHeader(context, currentBalanceMinor, currencySymbol),
                  const SizedBox(height: 28),
                  _buildBucketHeading(customIcons),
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
                  if (children.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    _buildSubcategoriesSection(currencySymbol, children, allocatedMinor, customIcons),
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

  Widget _buildHeader(BuildContext context, int currentBalanceMinor, String currencySymbol) {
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
          onTap: () => _showBucketOptionsMenu(context, currentBalanceMinor, currencySymbol),
        ),
      ],
    );
  }

  Widget _buildBucketHeading(Map<String, String> customIcons) {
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
          child: Center(
            child: CategoryIconHelper.buildWidget(
              rawIcon: customIcons[widget.node.entity.category.id],
              categoryName: _currentName,
              fallbackIcon: widget.icon,
              size: 27,
              color: dark,
            ),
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

  Widget _buildSubcategoriesSection(
    String currencySymbol,
    List<CategoryTreeNode> children,
    int parentAllocatedMinor,
    Map<String, String> customIcons,
  ) {
    final parentCatId = widget.node.entity.category.id;
    final allocationsAsync = ref.watch(categoryAllocationsProvider(parentCatId));
    final subAllocMap = allocationsAsync.value ?? {};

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
            if (children.isNotEmpty) ...[
              GestureDetector(
                onTap: () => _showSubcategoryAllocationSheet(context, children),
                child: const Text(
                  'Manage %',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF658A47),
                  ),
                ),
              ),
              const SizedBox(width: 14),
            ],
            GestureDetector(
              onTap: () => _showAddSubcategoryDialog(context),
              child: const Text(
                '+ Add',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: dark),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...children.map((child) {
          final childId = child.entity.category.id;
          final bp = subAllocMap[childId] ?? (10000 ~/ children.length);
          final pctStr = '${(bp / 100).toStringAsFixed(0)}%';
          final childAllocatedMinor = (parentAllocatedMinor * bp) ~/ 10000;

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFECEEE9)),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _showSubcategoryOptionsMenu(context, child, currencySymbol),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F4EF),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Center(
                          child: CategoryIconHelper.buildWidget(
                            rawIcon: customIcons[childId],
                            categoryName: child.entity.category.name,
                            fallbackIcon: Icons.subdirectory_arrow_right_rounded,
                            size: 18,
                            color: dark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              child.entity.category.name,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: dark),
                            ),
                            if (parentAllocatedMinor > 0) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Allocated: ${_formatCurrency(childAllocatedMinor, currencySymbol)}',
                                style: const TextStyle(fontSize: 10, color: muted, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F4EF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          pctStr,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: dark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.more_vert_rounded,
                        size: 18,
                        color: muted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  void _showSubcategoryAllocationSheet(BuildContext context, List<CategoryTreeNode> children) {
    final parentCatId = widget.node.entity.category.id;
    SubcategoryAllocationModal.show(
      context,
      parentCategoryId: parentCatId,
      parentCategoryName: _currentName,
      children: children,
      onSaved: () {
        ref.invalidate(categoryAllocationsProvider(parentCatId));
        ref.invalidate(categoryTreeProvider);
        ref.invalidate(dashboardStateProvider);
      },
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
    final customIcons = ref.read(categoryIconsMapProvider).value ?? {};
    String? selectedIcon = customIcons[widget.node.entity.category.id];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            'Rename Bucket',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: dark),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () async {
                      final picked = await CategoryIconPickerSheet.show(
                        context,
                        initialIcon: selectedIcon,
                      );
                      if (picked != null) {
                        setDialogState(() => selectedIcon = picked);
                      }
                    },
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: widget.color.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFECEEE9)),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CategoryIconHelper.buildWidget(
                            rawIcon: selectedIcon,
                            categoryName: controller.text,
                            fallbackIcon: widget.icon,
                            size: 25,
                            color: dark,
                          ),
                          Positioned(
                            right: 2,
                            bottom: 2,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: dark,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.edit, size: 8, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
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
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Tap the icon to change to an Apple emoji or icon',
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ],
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
                if (newName.isEmpty) return;
                Navigator.pop(ctx);
                try {
                  await ref.read(configurationServiceProvider).renameCategory(
                    widget.node.entity.category.id,
                    newName,
                    icon: selectedIcon,
                  );
                  setState(() => _currentName = newName);
                  ref.invalidate(categoryIconsMapProvider);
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
              child: const Text('Save', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddSubcategoryDialog(BuildContext context) {
    final controller = TextEditingController();
    String? selectedIcon;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            'New subcategory in $_currentName',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: dark),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () async {
                      final picked = await CategoryIconPickerSheet.show(
                        context,
                        initialIcon: selectedIcon,
                      );
                      if (picked != null) {
                        setDialogState(() => selectedIcon = picked);
                      }
                    },
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F4EF),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFECEEE9)),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CategoryIconHelper.buildWidget(
                            rawIcon: selectedIcon,
                            categoryName: controller.text,
                            fallbackIcon: Icons.add_rounded,
                            size: 24,
                            color: dark,
                          ),
                          Positioned(
                            right: 2,
                            bottom: 2,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: dark,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.edit, size: 8, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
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
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Tap the icon to pick an Apple emoji or icon',
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ],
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
                  await ref.read(configurationServiceProvider).addCategory(
                    text,
                    parentId: widget.node.entity.category.id,
                    icon: selectedIcon,
                  );
                  ref.invalidate(categoryIconsMapProvider);
                  ref.invalidate(categoryTreeProvider);
                  ref.invalidate(categoryAllocationsProvider(widget.node.entity.category.id));
                  ref.invalidate(dashboardStateProvider);
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error adding subcategory: $e'), backgroundColor: Colors.redAccent),
                    );
                  }
                }
              },
              child: const Text('Add', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  void _showSubcategoryOptionsMenu(BuildContext context, CategoryTreeNode child, String currencySymbol) {
    final subCatId = child.entity.category.id;
    final subCatName = child.entity.category.name;
    final customIcons = ref.read(categoryIconsMapProvider).value ?? {};

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F3EE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: CategoryIconHelper.buildWidget(
                      rawIcon: customIcons[subCatId],
                      categoryName: subCatName,
                      fallbackIcon: Icons.subdirectory_arrow_right_rounded,
                      size: 20,
                      color: dark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subCatName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            color: dark,
                            letterSpacing: -0.4,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Subcategory options',
                          style: TextStyle(
                            fontSize: 11,
                            color: muted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _buildSheetActionTile(
                icon: Icons.edit_outlined,
                iconColor: dark,
                iconBg: const Color(0xFFF2F4EF),
                title: 'Rename Subcategory',
                subtitle: 'Update this subcategory name',
                titleColor: dark,
                onTap: () {
                  Navigator.pop(ctx);
                  _showRenameSubcategoryDialog(context, subCatId, subCatName);
                },
              ),
              const SizedBox(height: 10),
              _buildSheetActionTile(
                icon: Icons.delete_outline_rounded,
                iconColor: const Color(0xFFD32F2F),
                iconBg: const Color(0xFFFFECEB),
                title: 'Delete Subcategory',
                subtitle: 'Safely transfer balance and reallocate percentage',
                titleColor: const Color(0xFFD32F2F),
                onTap: () {
                  Navigator.pop(ctx);
                  _showSafeDeleteSubcategoryDialog(context, child, currencySymbol);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSheetActionTile({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required Color titleColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFFF7F8F5),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: muted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: Color(0xFFB0B4AC),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRenameSubcategoryDialog(BuildContext context, String subCatId, String currentSubName) {
    final controller = TextEditingController(text: currentSubName);
    final customIcons = ref.read(categoryIconsMapProvider).value ?? {};
    String? selectedIcon = customIcons[subCatId];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            'Rename Subcategory',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: dark),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () async {
                      final picked = await CategoryIconPickerSheet.show(
                        context,
                        initialIcon: selectedIcon,
                      );
                      if (picked != null) {
                        setDialogState(() => selectedIcon = picked);
                      }
                    },
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F4EF),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFECEEE9)),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CategoryIconHelper.buildWidget(
                            rawIcon: selectedIcon,
                            categoryName: controller.text,
                            fallbackIcon: Icons.subdirectory_arrow_right_rounded,
                            size: 24,
                            color: dark,
                          ),
                          Positioned(
                            right: 2,
                            bottom: 2,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: dark,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.edit, size: 8, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      autofocus: true,
                      style: const TextStyle(fontWeight: FontWeight.w600, color: dark),
                      decoration: InputDecoration(
                        hintText: 'New subcategory name',
                        filled: true,
                        fillColor: bg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Tap the icon to pick an Apple emoji or icon',
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ],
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
                if (newName.isEmpty) return;
                Navigator.pop(ctx);
                try {
                  await ref.read(configurationServiceProvider).renameCategory(
                    subCatId,
                    newName,
                    icon: selectedIcon,
                  );
                  ref.invalidate(categoryIconsMapProvider);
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
              child: const Text('Save', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSafeDeleteSubcategoryDialog(
    BuildContext context,
    CategoryTreeNode child,
    String currencySymbol,
  ) async {
    final subCatId = child.entity.category.id;
    int childBal = 0;
    if (child.entity.accountId != null) {
      childBal = await ref.read(balanceServiceProvider).getAccountBalance(child.entity.accountId!);
    }
    final parentCatId = widget.node.entity.category.id;
    final allocations = await ref.read(categoryAllocationsProvider(parentCatId).future);
    final bp = allocations[subCatId] ?? (10000 ~/ (liveNode.children.isNotEmpty ? liveNode.children.length : 1));

    if (!context.mounted) return;

    final deleted = await SafeDeleteCategoryModal.show(
      context,
      node: child,
      isBucket: false,
      parentNode: liveNode,
      currentBalance: childBal,
      percentageBasisPoints: bp,
      currencySymbol: currencySymbol,
    );

    if (deleted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted subcategory "${child.entity.category.name}"')),
      );
    }
  }

  void _showBucketOptionsMenu(BuildContext context, int currentBalanceMinor, String currencySymbol) {
    final isGoals = liveNode.entity.category.name.toLowerCase() == 'goals';
    final customIcons = ref.read(categoryIconsMapProvider).value ?? {};

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: widget.color.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: CategoryIconHelper.buildWidget(
                      rawIcon: customIcons[liveNode.entity.category.id],
                      categoryName: liveNode.entity.category.name,
                      fallbackIcon: widget.icon,
                      size: 20,
                      color: dark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _currentName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            color: dark,
                            letterSpacing: -0.4,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Bucket settings',
                          style: TextStyle(
                            fontSize: 11,
                            color: muted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _buildSheetActionTile(
                icon: Icons.edit_outlined,
                iconColor: dark,
                iconBg: const Color(0xFFF2F4EF),
                title: 'Rename Bucket',
                subtitle: 'Update this bucket name',
                titleColor: dark,
                onTap: () {
                  Navigator.pop(ctx);
                  _showRenameDialog(context);
                },
              ),
              const SizedBox(height: 10),
              _buildSheetActionTile(
                icon: Icons.add_rounded,
                iconColor: dark,
                iconBg: const Color(0xFFF2F4EF),
                title: 'Add Subcategory',
                subtitle: 'Create a new subcategory inside this bucket',
                titleColor: dark,
                onTap: () {
                  Navigator.pop(ctx);
                  _showAddSubcategoryDialog(context);
                },
              ),
              if (!isGoals) ...[
                const SizedBox(height: 10),
                _buildSheetActionTile(
                  icon: Icons.delete_outline_rounded,
                  iconColor: const Color(0xFFD32F2F),
                  iconBg: const Color(0xFFFFECEB),
                  title: 'Delete Bucket',
                  subtitle: 'Safely transfer balance and reallocate percentage',
                  titleColor: const Color(0xFFD32F2F),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final deleted = await SafeDeleteCategoryModal.show(
                      context,
                      node: liveNode,
                      isBucket: true,
                      currentBalance: currentBalanceMinor,
                      percentageBasisPoints: widget.percentageBasisPoints,
                      currencySymbol: currencySymbol,
                    );
                    if (deleted == true && context.mounted) {
                      Navigator.maybePop(context);
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class SubcategoryAllocationModal extends ConsumerStatefulWidget {
  final String parentCategoryId;
  final String parentCategoryName;
  final List<CategoryTreeNode> children;
  final VoidCallback? onSaved;

  const SubcategoryAllocationModal({
    super.key,
    required this.parentCategoryId,
    required this.parentCategoryName,
    required this.children,
    this.onSaved,
  });

  static Future<void> show(
    BuildContext context, {
    required String parentCategoryId,
    required String parentCategoryName,
    required List<CategoryTreeNode> children,
    VoidCallback? onSaved,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SubcategoryAllocationModal(
        parentCategoryId: parentCategoryId,
        parentCategoryName: parentCategoryName,
        children: children,
        onSaved: onSaved,
      ),
    );
  }

  @override
  ConsumerState<SubcategoryAllocationModal> createState() => _SubcategoryAllocationModalState();
}

class _SubcategoryAllocationModalState extends ConsumerState<SubcategoryAllocationModal> {
  static const dark = Color(0xFF101110);
  static const lime = Color(0xFFB9F36B);

  late Map<String, int> _workingAllocations;
  String? _configId;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadAllocations();
  }

  Future<void> _loadAllocations() async {
    final db = ref.read(databaseProvider);
    final configs = await (db.select(db.allocationConfigs)
      ..where((c) => c.parentCategoryId.equals(widget.parentCategoryId))).get();

    final working = <String, int>{};
    if (configs.isNotEmpty) {
      _configId = configs.first.id;
      final rules = await (db.select(db.allocationRules)
        ..where((r) => r.configId.equals(_configId!))).get();
      for (final r in rules) {
        working[r.categoryId] = r.percentageBasisPoints;
      }
    }

    // Default evenly if no rules exist
    if (working.isEmpty && widget.children.isNotEmpty) {
      final each = 10000 ~/ widget.children.length;
      var remaining = 10000;
      for (int i = 0; i < widget.children.length; i++) {
        final catId = widget.children[i].entity.category.id;
        if (i == widget.children.length - 1) {
          working[catId] = remaining;
        } else {
          working[catId] = each;
          remaining -= each;
        }
      }
    } else {
      // Ensure all children are present in map
      for (final child in widget.children) {
        working.putIfAbsent(child.entity.category.id, () => 0);
      }
    }

    if (mounted) {
      setState(() {
        _workingAllocations = working;
        _isLoading = false;
      });
    }
  }

  int get _totalBasisPoints {
    if (_isLoading) return 0;
    return _workingAllocations.values.fold(0, (s, v) => s + v);
  }

  bool get _isValid => _totalBasisPoints == 10000;

  @override
  Widget build(BuildContext context) {
    final totalPercent = (_totalBasisPoints / 100).toStringAsFixed(0);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        16,
        22,
        MediaQuery.of(context).viewInsets.bottom + 30,
      ),
      child: _isLoading
          ? const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator(color: dark, strokeWidth: 2)),
            )
          : Column(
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
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Subcategory Allocation',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: dark,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            widget.parentCategoryName,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF858982),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(
                        color: _isValid ? const Color(0xFFE8F8D5) : const Color(0xFFFFEAEA),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        '$totalPercent% / 100%',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _isValid ? const Color(0xFF3B7B12) : Colors.redAccent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'Distribute the bucket percentage among its subcategories to total 100%.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF858982)),
                ),
                const SizedBox(height: 20),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: widget.children.map((child) {
                      final catId = child.entity.category.id;
                      final bp = _workingAllocations[catId] ?? 0;
                      final pct = bp / 100;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                child.entity.category.name,
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: dark),
                              ),
                              const Spacer(),
                              Text(
                                '${pct.toStringAsFixed(0)}%',
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: dark),
                              ),
                            ],
                          ),
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              activeTrackColor: dark,
                              inactiveTrackColor: const Color(0xFFECEEE9),
                              thumbColor: lime,
                              overlayColor: lime.withValues(alpha: 0.2),
                            ),
                            child: Slider(
                              value: pct.clamp(0.0, 100.0),
                              min: 0,
                              max: 100,
                              divisions: 100,
                              onChanged: (val) {
                                setState(() {
                                  _workingAllocations[catId] = (val * 100).round();
                                });
                              },
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isValid ? dark : Colors.grey.shade400,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: (_isValid && !_isSaving)
                        ? () async {
                            setState(() => _isSaving = true);
                            try {
                              if (_configId != null) {
                                await ref
                                    .read(configurationServiceProvider)
                                    .updateAllocations(_configId!, _workingAllocations);
                              }
                              widget.onSaved?.call();
                              if (context.mounted) Navigator.pop(context);
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                                );
                              }
                            } finally {
                              if (mounted) setState(() => _isSaving = false);
                            }
                          }
                        : null,
                    child: _isSaving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text(
                            'Save Subcategory Allocations',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                  ),
                ),
              ],
            ),
    );
  }
}
