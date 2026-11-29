import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/category_providers.dart';
import '../../providers/dashboard_providers.dart';
import '../../providers/service_providers.dart';
import '../entry/transfer/transfer_screen.dart';
import 'bucket_detail_screen.dart';
import 'categories_detailed_screen.dart';

class SafeDeleteCategoryModal extends ConsumerStatefulWidget {
  final CategoryTreeNode node;
  final bool isBucket;
  final CategoryTreeNode? parentNode;
  final int currentBalance;
  final int percentageBasisPoints;
  final String currencySymbol;

  const SafeDeleteCategoryModal({
    super.key,
    required this.node,
    required this.isBucket,
    this.parentNode,
    required this.currentBalance,
    required this.percentageBasisPoints,
    required this.currencySymbol,
  });

  static Future<bool?> show(
    BuildContext context, {
    required CategoryTreeNode node,
    required bool isBucket,
    CategoryTreeNode? parentNode,
    required int currentBalance,
    required int percentageBasisPoints,
    required String currencySymbol,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SafeDeleteCategoryModal(
        node: node,
        isBucket: isBucket,
        parentNode: parentNode,
        currentBalance: currentBalance,
        percentageBasisPoints: percentageBasisPoints,
        currencySymbol: currencySymbol,
      ),
    );
  }

  @override
  ConsumerState<SafeDeleteCategoryModal> createState() => _SafeDeleteCategoryModalState();
}

class _SafeDeleteCategoryModalState extends ConsumerState<SafeDeleteCategoryModal> {
  static const dark = Color(0xFF101110);
  static const muted = Color(0xFF858982);
  static const border = Color(0xFFECEEE9);
  static const danger = Color(0xFFD32F2F);
  static const dangerBg = Color(0xFFFFECEB);
  static const green = Color(0xFF2E7D32);
  static const greenBg = Color(0xFFE8F5E9);

  late int _liveBalance;
  late int _liveBasisPoints;
  bool _isDeleting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _liveBalance = widget.currentBalance;
    _liveBasisPoints = widget.percentageBasisPoints;
    _refreshState();
  }

  Future<void> _refreshState() async {
    if (!mounted) return;

    try {
      // Refresh Balance
      int bal = 0;
      if (widget.node.entity.accountId != null) {
        bal = await ref.read(balanceServiceProvider).getAccountBalance(widget.node.entity.accountId!);
      } else {
        for (final child in widget.node.children) {
          if (child.entity.accountId != null) {
            bal += await ref.read(balanceServiceProvider).getAccountBalance(child.entity.accountId!);
          }
        }
      }

      // Refresh Percentage
      final parentCatId = widget.node.entity.category.parentId;
      final allocations = await ref.read(categoryAllocationsProvider(parentCatId).future);
      final bp = allocations[widget.node.entity.category.id] ?? 0;

      if (mounted) {
        setState(() {
          _liveBalance = bal;
          _liveBasisPoints = bp;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final catName = widget.node.entity.category.name;
    final isLastSubcategory = !widget.isBucket &&
        widget.parentNode != null &&
        widget.parentNode!.children.length <= 1;

    final balanceCleared = _liveBalance <= 0;
    final allocationCleared = isLastSubcategory || _liveBasisPoints == 0;
    final canDelete = balanceCleared && allocationCleared;

    final formattedBalance = '${widget.currencySymbol}${(_liveBalance / 100.0).toStringAsFixed(2)}';
    final formattedPercent = '${(_liveBasisPoints / 100.0).toStringAsFixed(0)}%';

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        top: 24,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 28,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: canDelete ? dangerBg : const Color(0xFFFFF4E5),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    canDelete ? Icons.delete_forever_rounded : Icons.warning_amber_rounded,
                    color: canDelete ? danger : const Color(0xFFED6C02),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        canDelete ? 'Delete "$catName"?' : 'Actions Required',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: dark),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        canDelete
                            ? 'Ready for permanent deletion'
                            : 'Complete the steps below before deleting "$catName"',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: muted),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Instruction Banner
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFBFBF9),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border),
              ),
              child: const Text(
                'Alloc protects your finances: to ensure no money is lost and total income allocation always stays at 100%, please transfer any balance and set allocation to 0% first.',
                style: TextStyle(fontSize: 12, color: muted, height: 1.4),
              ),
            ),
            const SizedBox(height: 18),

            // Step 1: Balance Check
            _buildChecklistTile(
              isCompleted: balanceCleared,
              title: balanceCleared
                  ? 'Balance is ${widget.currencySymbol}0.00'
                  : 'Remaining Balance: $formattedBalance',
              subtitle: balanceCleared
                  ? 'All funds have been transferred.'
                  : 'Transfer remaining funds out so no money is lost.',
              actionLabel: balanceCleared ? null : 'Transfer Funds',
              onAction: () async {
                final sourceAccountId = widget.node.entity.accountId ??
                    (widget.node.children.isNotEmpty
                        ? widget.node.children.first.entity.accountId
                        : null);

                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => TransferScreen(
                      initialSourceAccountId: sourceAccountId,
                    ),
                  ),
                );
                await _refreshState();
              },
            ),
            const SizedBox(height: 12),

            // Step 2: Allocation Check
            if (isLastSubcategory)
              _buildChecklistTile(
                isCompleted: true,
                title: 'Only Subcategory',
                subtitle:
                    'Deleting this restores "${widget.parentNode?.entity.category.name}" as a spendable bucket with its existing allocation.',
                actionLabel: null,
                onAction: null,
              )
            else
              _buildChecklistTile(
                isCompleted: allocationCleared,
                title: allocationCleared
                    ? 'Allocation is 0%'
                    : 'Active Allocation: $formattedPercent',
                subtitle: allocationCleared
                    ? 'Income will no longer be routed here.'
                    : 'Reallocate this percentage to other categories to keep total income at 100%.',
                actionLabel: allocationCleared ? null : 'Adjust %',
                onAction: () async {
                  if (widget.isBucket) {
                    await CategoriesDetailedScreen.showAllocationModal(context, ref);
                  } else if (widget.parentNode != null) {
                    await SubcategoryAllocationModal.show(
                      context,
                      parentCategoryId: widget.parentNode!.entity.category.id,
                      parentCategoryName: widget.parentNode!.entity.category.name,
                      children: widget.parentNode!.children,
                    );
                  }
                  await _refreshState();
                },
              ),
            const SizedBox(height: 20),

            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: dangerBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: danger, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: dark,
                      side: const BorderSide(color: border),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _isDeleting ? null : () => Navigator.pop(context),
                    child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: canDelete ? danger : const Color(0xFFE2E4DE),
                      foregroundColor: canDelete ? Colors.white : muted,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: (canDelete && !_isDeleting) ? _handleDelete : null,
                    child: _isDeleting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                          )
                        : Text(
                            canDelete ? 'Delete Category' : 'Actions Required',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: canDelete ? Colors.white : muted,
                            ),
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

  Widget _buildChecklistTile({
    required bool isCompleted,
    required String title,
    required String subtitle,
    required String? actionLabel,
    required VoidCallback? onAction,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isCompleted ? const Color(0xFFF8FAF7) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isCompleted ? const Color(0xFFD6E9D5) : border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: isCompleted ? greenBg : const Color(0xFFFFF4E5),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isCompleted ? Icons.check_rounded : Icons.priority_high_rounded,
              color: isCompleted ? green : const Color(0xFFED6C02),
              size: 16,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: isCompleted ? dark : const Color(0xFFC2410C),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 11, color: muted, height: 1.35),
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: onAction,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: dark,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            actionLabel,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_forward_rounded, size: 12, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleDelete() async {
    setState(() {
      _isDeleting = true;
      _errorMessage = null;
    });

    try {
      final configService = ref.read(configurationServiceProvider);

      await configService.deleteCategory(
        widget.node.entity.category.id,
      );

      // Invalidate relevant providers to immediately update the dashboard & trees
      ref.invalidate(categoryTreeProvider);
      ref.invalidate(spendableCategoriesProvider);
      ref.invalidate(dashboardStateProvider);
      if (widget.parentNode != null) {
        ref.invalidate(categoryAllocationsProvider(widget.parentNode!.entity.category.id));
        ref.invalidate(bucketNodeProvider(widget.parentNode!.entity.category.id));
      }
      ref.invalidate(categoryAllocationsProvider(null));

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isDeleting = false;
          _errorMessage = e.toString().replaceFirst('Exception: ', '').replaceFirst('ArgumentError: ', '');
        });
      }
    }
  }
}
