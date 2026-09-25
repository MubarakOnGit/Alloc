import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../components/app_balance_display.dart';
import '../../providers/dashboard_providers.dart';
import '../../providers/database_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/category_providers.dart';
import '../../providers/transaction_providers.dart';
import '../dashboard/portfolio_pie_chart.dart';

class CategoriesDetailedScreen extends ConsumerStatefulWidget {
  const CategoriesDetailedScreen({super.key});
  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const CategoriesDetailedScreen());
  @override
  ConsumerState<CategoriesDetailedScreen> createState() =>
      _CategoriesDetailedScreenState();
}

class _CategoriesDetailedScreenState
    extends ConsumerState<CategoriesDetailedScreen> {
  bool _isLoading = false;
  bool _isSaving = false;
  bool _initialized = false;

  // configId -> { categoryId -> basisPoints }
  final Map<String, Map<String, int>> _allocations = {};
  // parentCategoryId (null=root) -> configId
  final Map<String?, String> _configIds = {};
  // categoryId -> 7 opacity values
  final Map<String, List<double>> _dotCache = {};
  // Root-level live total
  final ValueNotifier<int> _rootLiveBp = ValueNotifier<int>(0);
  // Per-subgroup live totals: parentCatId -> notifier
  final Map<String, ValueNotifier<int>> _subLiveBp = {};
  // Live drag overrides for root
  final Map<String, int> _rootDragOverrides = {};
  // Live drag overrides per sub-group
  final Map<String, Map<String, int>> _subDragOverrides = {};
  // Expanded root cards
  final Set<String> _expanded = {};

  bool get _isValid {
    if (!_initialized) return false;
    final rootConfigId = _configIds[null];
    if (rootConfigId == null) return false;
    final rootGroup = _allocations[rootConfigId];
    if (rootGroup == null || rootGroup.isEmpty) return false;
    if (rootGroup.values.fold(0, (s, v) => s + v) != 10000) return false;
    for (final entry in _configIds.entries) {
      if (entry.key == null) continue;
      final subGroup = _allocations[entry.value];
      if (subGroup != null && subGroup.isNotEmpty) {
        if (subGroup.values.fold(0, (s, v) => s + v) != 10000) return false;
      }
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _loadCurrentRules(ref.read(databaseProvider));
      _rebuildDotCache();
      _syncAllLiveTotals();
    });
  }

  @override
  void dispose() {
    _rootLiveBp.dispose();
    for (final n in _subLiveBp.values) {
      n.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCurrentRules(AppDatabase db) async {
    final configs = await db.select(db.allocationConfigs).get();
    final rules = await db.select(db.allocationRules).get();
    final newAllocations = <String, Map<String, int>>{};
    final newConfigIds = <String?, String>{};
    for (final config in configs) {
      newConfigIds[config.parentCategoryId] = config.id;
      newAllocations[config.id] = {};
    }
    for (final rule in rules) {
      if (newAllocations.containsKey(rule.configId)) {
        newAllocations[rule.configId]![rule.categoryId] = rule.percentageBasisPoints;
      }
    }
    if (mounted) {
      setState(() {
        _configIds..clear()..addAll(newConfigIds);
        _allocations..clear()..addAll(newAllocations);
        _initialized = true;
      });
    }
  }

  void _rebuildDotCache() {
    final transactions = ref.read(transactionHistoryProvider).asData?.value ?? [];
    final tree = ref.read(categoryTreeProvider).asData?.value ?? [];
    final now = DateTime.now();
    final newCache = <String, List<double>>{};
    void processNode(CategoryTreeNode node) {
      final catName = node.entity.category.name;
      final catId = node.entity.category.id;
      final dots = List<double>.filled(7, 0.12);
      for (int i = 0; i < 7; i++) {
        final targetDate = now.subtract(Duration(days: 6 - i));
        final has = transactions.any((tx) {
          final d = tx.date.toLocal();
          return d.year == targetDate.year && d.month == targetDate.month &&
              d.day == targetDate.day &&
              (tx.sourceName == catName || tx.destinationName == catName);
        });
        if (has) dots[i] = 1.0;
      }
      newCache[catId] = dots;
      for (final child in node.children) {
        processNode(child);
      }
    }
    for (final node in tree) {
      processNode(node);
    }
    if (mounted) setState(() => _dotCache.addAll(newCache));
  }

  void _syncAllLiveTotals() {
    _syncRootLiveTotal();
    for (final entry in _configIds.entries) {
      if (entry.key != null) _syncSubLiveTotal(entry.key!);
    }
  }

  void _syncRootLiveTotal() {
    final rootConfigId = _configIds[null];
    if (rootConfigId == null) return;
    final base = Map<String, int>.from(_allocations[rootConfigId] ?? {});
    base.addAll(_rootDragOverrides);
    _rootLiveBp.value = base.values.fold(0, (s, v) => s + v);
  }

  void _syncSubLiveTotal(String parentCatId) {
    final configId = _configIds[parentCatId];
    if (configId == null) return;
    final base = Map<String, int>.from(_allocations[configId] ?? {});
    base.addAll(_subDragOverrides[parentCatId] ?? {});
    _subLiveBp.putIfAbsent(parentCatId, () => ValueNotifier<int>(0)).value =
        base.values.fold(0, (s, v) => s + v);
  }

  ValueNotifier<int> _subNotifier(String parentCatId) =>
      _subLiveBp.putIfAbsent(parentCatId, () => ValueNotifier<int>(0));

  Future<void> _saveAllocations() async {
    if (!_isValid) return;
    setState(() => _isSaving = true);
    try {
      for (final entry in _allocations.entries) {
        final group = entry.value;
        if (group.isEmpty) continue;
        if (group.values.fold(0, (s, v) => s + v) != 10000) continue;
        await ref.read(configurationServiceProvider).updateAllocations(entry.key, group);
      }
      ref.invalidate(dashboardStateProvider);
      ref.invalidate(allocationBreakdownProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Allocations saved successfully!')));
      }
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _addCategory({String? parentId}) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.appColors.surfaceElevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(parentId == null ? 'New Category' : 'New Subcategory', style: AppTypography.title),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: AppTypography.body.copyWith(color: context.appColors.textPrimary),
          decoration: InputDecoration(
            hintText: 'Name',
            hintStyle: AppTypography.body.copyWith(color: context.appColors.textSecondary),
            filled: true,
            fillColor: Theme.of(context).brightness == Brightness.dark
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.black.withValues(alpha: 0.05),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.appColors.primaryAction,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    setState(() => _isLoading = true);
    try {
      await ref.read(configurationServiceProvider).addCategory(name.trim(), parentId: parentId);
      ref.invalidate(dashboardStateProvider);
      ref.invalidate(categoryTreeProvider);
      _initialized = false;
      if (parentId != null) _expanded.add(parentId);
      await _loadCurrentRules(ref.read(databaseProvider));
      _rebuildDotCache();
      _syncAllLiveTotals();
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _renameCategory(String id, String currentName) async {
    final controller = TextEditingController(text: currentName);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.appColors.surfaceElevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Rename', style: AppTypography.title),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: AppTypography.body.copyWith(color: context.appColors.textPrimary),
          decoration: InputDecoration(
            hintText: 'New Name',
            hintStyle: AppTypography.body.copyWith(color: context.appColors.textSecondary),
            filled: true,
            fillColor: Theme.of(context).brightness == Brightness.dark
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.black.withValues(alpha: 0.05),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.appColors.primaryAction,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    setState(() => _isLoading = true);
    try {
      await ref.read(configurationServiceProvider).renameCategory(id, name.trim());
      ref.invalidate(dashboardStateProvider);
      ref.invalidate(categoryTreeProvider);
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteCategory(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.appColors.surfaceElevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Delete Category?', style: AppTypography.title),
        content: Text('This will permanently delete the category and all its data.', style: AppTypography.body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.appColors.expense,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _isLoading = true);
    try {
      await ref.read(configurationServiceProvider).deleteCategory(id);
      ref.invalidate(dashboardStateProvider);
      ref.invalidate(categoryTreeProvider);
      _expanded.remove(id);
      _initialized = false;
      await _loadCurrentRules(ref.read(databaseProvider));
      _rebuildDotCache();
      _syncAllLiveTotals();
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(dashboardStateProvider);
    final treeAsync = ref.watch(categoryTreeProvider);
    ref.listen(transactionHistoryProvider, (previous, next) => _rebuildDotCache());
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F11),
      body: SafeArea(
        child: stateAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e', style: const TextStyle(color: Colors.white))),
          data: (state) => treeAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error: $e', style: const TextStyle(color: Colors.white))),
            data: (tree) => _buildBody(state.categoryBalances, tree),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(List<CategoryBalance> categoryBalances, List<CategoryTreeNode> tree) {
    final rootConfigId = _configIds[null];
    return Column(
      children: [
        _buildAppBar(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                const SizedBox(height: 8),
                if (rootConfigId != null) _buildProgressBar(_rootLiveBp),
                const SizedBox(height: 20),
                Expanded(
                  child: tree.isEmpty
                      ? const Center(child: Text('No categories found.\nTap + to create one.',
                            textAlign: TextAlign.center, style: TextStyle(color: Colors.white54)))
                      : ListView.separated(
                          padding: const EdgeInsets.only(bottom: 120),
                          itemCount: tree.length,
                          separatorBuilder: (context, index) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final node = tree[index];
                            final catId = node.entity.category.id;
                            final catBalance = categoryBalances.where((c) => c.categoryId == catId).firstOrNull;
                            final rId = _configIds[null];
                            final groupBp = rId != null ? (_allocations[rId] ?? {}) : <String, int>{};
                            return _RootCategorySection(
                              key: ValueKey(catId),
                              node: node,
                              catBalance: catBalance,
                              color: getCategoryColor(index),
                              currentBp: groupBp[catId] ?? 0,
                              dots: _dotCache[catId] ?? List<double>.filled(7, 0.12),
                              isExpanded: _expanded.contains(catId),
                              subAllocations: _allocations[_configIds[catId] ?? ''] ?? {},
                              subLiveNotifier: node.children.isNotEmpty ? _subNotifier(catId) : null,
                              subDotCache: _dotCache,
                              categoryBalances: categoryBalances,
                              onRootDragUpdate: (val) {
                                if (rId != null) { _rootDragOverrides[catId] = val; _syncRootLiveTotal(); }
                              },
                              onRootDragEnd: (val) {
                                _rootDragOverrides.remove(catId);
                                if (rId != null) { setState(() => _allocations[rId]![catId] = val); _syncRootLiveTotal(); }
                              },
                              onSubDragUpdate: (subCatId, val) {
                                _subDragOverrides.putIfAbsent(catId, () => {})[subCatId] = val;
                                _syncSubLiveTotal(catId);
                              },
                              onSubDragEnd: (subCatId, val) {
                                _subDragOverrides[catId]?.remove(subCatId);
                                final subCfg = _configIds[catId];
                                if (subCfg != null) { setState(() => _allocations[subCfg]![subCatId] = val); _syncSubLiveTotal(catId); }
                              },
                              onToggleExpand: () => setState(() {
                                if (_expanded.contains(catId)) {
                                  _expanded.remove(catId);
                                } else {
                                  _expanded.add(catId);
                                }
                              }),
                              onRename: () => _renameCategory(catId, node.entity.category.name),
                              onDelete: () => _deleteCategory(catId),
                              onAddSub: () => _addCategory(parentId: catId),
                              onRenameChild: (id, name) => _renameCategory(id, name),
                              onDeleteChild: (id) => _deleteCategory(id),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 36, height: 36,
              decoration: BoxDecoration(color: const Color(0xFF1C1C1E), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 16),
            ),
          ),
          const SizedBox(width: 12),
          const Text('Categories', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: 0.3)),
          const Spacer(),
          if (_isLoading) const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
          GestureDetector(
            onTap: _isLoading ? null : () => _addCategory(),
            child: Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFF1C1C1E),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1),
              ),
              child: const Icon(Icons.add_rounded, color: Colors.white, size: 20),
            ),
          ),
          const SizedBox(width: 8),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: (_isValid && !_isSaving) ? 1.0 : 0.4,
            child: GestureDetector(
              onTap: (_isValid && !_isSaving) ? _saveAllocations : null,
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF34D399), Color(0xFF10B981)]),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: _isValid
                      ? [BoxShadow(color: const Color(0xFF34D399).withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))]
                      : null,
                ),
                alignment: Alignment.center,
                child: _isSaving
                    ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                    : const Text('Save', style: TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildProgressBar(ValueNotifier<int> notifier) {
    return ValueListenableBuilder<int>(
      valueListenable: notifier,
      builder: (context, totalBp, _) {
        final isValid = totalBp == 10000;
        final totalPct = totalBp / 100.0;
        final fillPct = totalPct.clamp(0.0, 100.0);
        final color = isValid ? const Color(0xFF34D399) : const Color(0xFFFB7185);
        final colorEnd = isValid ? const Color(0xFF5EEAD4) : const Color(0xFFFDA4AF);
        return Container(
          height: 44,
          decoration: BoxDecoration(color: const Color(0xFF1C1C1E), borderRadius: BorderRadius.circular(22)),
          child: Stack(
            children: [
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                decoration: BoxDecoration(color: const Color(0xFF2C2C2E), borderRadius: BorderRadius.circular(16)),
              ),
              LayoutBuilder(builder: (context, constraints) {
                final width = (constraints.maxWidth - 12) > 0 ? (constraints.maxWidth - 12) : 0.0;
                final activeWidth = (width * (fillPct / 100.0)).clamp(0.0, width);
                return Row(children: [
                  Container(
                    margin: const EdgeInsets.only(left: 6, top: 6, bottom: 6),
                    width: activeWidth,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [color, colorEnd]),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 8, spreadRadius: 1)],
                    ),
                  ),
                ]);
              }),
              Positioned.fill(
                child: Center(
                  child: Text('${totalPct.toInt()}%',
                      style: TextStyle(color: isValid ? Colors.white : const Color(0xFFFB7185), fontSize: 16, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─── Root category section (card + expandable sub-panel) ──────────────────────
class _RootCategorySection extends StatelessWidget {
  final CategoryTreeNode node;
  final CategoryBalance? catBalance;
  final Color color;
  final int currentBp;
  final List<double> dots;
  final bool isExpanded;
  final Map<String, int> subAllocations;
  final ValueNotifier<int>? subLiveNotifier;
  final Map<String, List<double>> subDotCache;
  final List<CategoryBalance> categoryBalances;
  final ValueChanged<int> onRootDragUpdate;
  final ValueChanged<int> onRootDragEnd;
  final void Function(String, int) onSubDragUpdate;
  final void Function(String, int) onSubDragEnd;
  final VoidCallback onToggleExpand;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback onAddSub;
  final void Function(String, String) onRenameChild;
  final void Function(String) onDeleteChild;

  const _RootCategorySection({
    super.key,
    required this.node,
    required this.catBalance,
    required this.color,
    required this.currentBp,
    required this.dots,
    required this.isExpanded,
    required this.subAllocations,
    required this.subLiveNotifier,
    required this.subDotCache,
    required this.categoryBalances,
    required this.onRootDragUpdate,
    required this.onRootDragEnd,
    required this.onSubDragUpdate,
    required this.onSubDragEnd,
    required this.onToggleExpand,
    required this.onRename,
    required this.onDelete,
    required this.onAddSub,
    required this.onRenameChild,
    required this.onDeleteChild,
  });

  @override
  Widget build(BuildContext context) {
    final hasChildren = node.children.isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _AllocationCard(
          key: ValueKey('root_${node.entity.category.id}'),
          name: node.entity.category.name,
          balance: catBalance?.balance ?? 0,
          color: color,
          currentBp: currentBp,
          dots: dots,
          trailing: hasChildren
              ? GestureDetector(
                  onTap: onToggleExpand,
                  child: AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Icons.keyboard_arrow_down_rounded, color: color.withValues(alpha: 0.8), size: 22),
                  ),
                )
              : null,
          menuItems: [
            if (!hasChildren)
              PopupMenuItem(
                value: 'add',
                child: Row(children: [
                  const Icon(Icons.add_circle_outline_rounded, color: Colors.white54, size: 16),
                  const SizedBox(width: 8),
                  const Text('Add Subcategory', style: TextStyle(color: Colors.white)),
                ]),
              ),
            PopupMenuItem(
              value: 'edit',
              child: Row(children: [
                const Icon(Icons.edit_outlined, color: Colors.white54, size: 16),
                const SizedBox(width: 8),
                const Text('Rename', style: TextStyle(color: Colors.white)),
              ]),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Row(children: [
                const Icon(Icons.delete_outline_rounded, color: Color(0xFFFB7185), size: 16),
                const SizedBox(width: 8),
                const Text('Delete', style: TextStyle(color: Color(0xFFFB7185))),
              ]),
            ),
          ],
          onMenuSelected: (val) {
            if (val == 'add') onAddSub();
            if (val == 'edit') onRename();
            if (val == 'delete') onDelete();
          },
          onDragUpdate: onRootDragUpdate,
          onDragEnd: onRootDragEnd,
        ),
        if (hasChildren)
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 250),
            sizeCurve: Curves.easeInOut,
            crossFadeState: isExpanded ? CrossFadeState.showFirst : CrossFadeState.showSecond,
            firstChild: _buildSubPanel(context),
            secondChild: const SizedBox.shrink(),
          ),
      ],
    );
  }

  Widget _buildSubPanel(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF161618),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.15), width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Container(width: 3, height: 14, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Split of ${node.entity.category.name}',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 0.3),
                      overflow: TextOverflow.ellipsis),
                ),
                GestureDetector(
                  onTap: onAddSub,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, color: color, size: 13),
                        const SizedBox(width: 3),
                        Text('Add', style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (subLiveNotifier != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _CategoriesDetailedScreenState._buildProgressBar(subLiveNotifier!),
            ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: node.children.asMap().entries.map((entry) {
                final i = entry.key;
                final child = entry.value;
                final childId = child.entity.category.id;
                final childBalance = categoryBalances.where((c) => c.categoryId == childId).firstOrNull;
                final subColor = Color.lerp(color, Colors.white, 0.25 + i * 0.12)!;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _AllocationCard(
                    key: ValueKey('sub_$childId'),
                    name: child.entity.category.name,
                    balance: childBalance?.balance ?? 0,
                    color: subColor,
                    currentBp: subAllocations[childId] ?? 0,
                    dots: subDotCache[childId] ?? List<double>.filled(7, 0.12),
                    isSubCard: true,
                    menuItems: [
                      PopupMenuItem(
                        value: 'edit',
                        child: Row(children: [
                          const Icon(Icons.edit_outlined, color: Colors.white54, size: 16),
                          const SizedBox(width: 8),
                          const Text('Rename', style: TextStyle(color: Colors.white)),
                        ]),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(children: [
                          const Icon(Icons.delete_outline_rounded, color: Color(0xFFFB7185), size: 16),
                          const SizedBox(width: 8),
                          const Text('Delete', style: TextStyle(color: Color(0xFFFB7185))),
                        ]),
                      ),
                    ],
                    onMenuSelected: (val) {
                      if (val == 'edit') onRenameChild(childId, child.entity.category.name);
                      if (val == 'delete') onDeleteChild(childId);
                    },
                    onDragUpdate: (val) => onSubDragUpdate(childId, val),
                    onDragEnd: (val) => onSubDragEnd(childId, val),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── _AllocationCard — shared drag-to-allocate card ───────────────────────────
class _AllocationCard extends StatefulWidget {
  final String name;
  final int balance;
  final Color color;
  final int currentBp;
  final List<double> dots;
  final bool isSubCard;
  final Widget? trailing;
  final List<PopupMenuItem<String>> menuItems;
  final ValueChanged<String> onMenuSelected;
  final ValueChanged<int> onDragUpdate;
  final ValueChanged<int> onDragEnd;

  const _AllocationCard({
    super.key,
    required this.name,
    required this.balance,
    required this.color,
    required this.currentBp,
    required this.dots,
    this.isSubCard = false,
    this.trailing,
    required this.menuItems,
    required this.onMenuSelected,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  @override
  State<_AllocationCard> createState() => _AllocationCardState();
}

class _AllocationCardState extends State<_AllocationCard> {
  late double _localPct;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    _localPct = (widget.currentBp / 100.0).clamp(0.0, 100.0);
  }

  @override
  void didUpdateWidget(covariant _AllocationCard old) {
    super.didUpdateWidget(old);
    if (!_isDragging) _localPct = (widget.currentBp / 100.0).clamp(0.0, 100.0);
  }

  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(widget.isSubCard ? 16 : 20);
    return GestureDetector(
      onLongPressStart: (_) => setState(() => _isDragging = true),
      onLongPressEnd: (_) { setState(() => _isDragging = false); widget.onDragEnd(_localPct.round() * 100); },
      onLongPressMoveUpdate: (details) {
        final box = context.findRenderObject() as RenderBox?;
        if (box == null) return;
        final newPct = ((box.globalToLocal(details.globalPosition).dx / box.size.width) * 100).clamp(0.0, 100.0);
        if ((newPct - _localPct).abs() >= 0.5) {
          setState(() => _localPct = newPct);
          widget.onDragUpdate(newPct.round() * 100);
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: widget.isSubCard ? const Color(0xFF1E1E20) : const Color(0xFF1C1C1E),
          borderRadius: br,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: (_localPct / 100.0).clamp(0.0, 1.0),
                child: DecoratedBox(decoration: BoxDecoration(color: widget.color.withValues(alpha: _isDragging ? 0.22 : 0.12))),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.isSubCard ? 14 : 20, vertical: widget.isSubCard ? 14 : 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 4,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.name,
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: widget.isSubCard ? 13 : 15, fontWeight: FontWeight.w500),
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: AppBalanceDisplay(
                            minorUnits: widget.balance,
                            valueStyle: TextStyle(color: Colors.white, fontSize: widget.isSubCard ? 20 : 26, fontWeight: FontWeight.w700, height: 1.0),
                          ),
                        ),
                        Text('AED', style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: widget.isSubCard ? 11 : 13, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 5,
                        runSpacing: 4,
                        children: widget.dots.map((opacity) {
                          final sz = widget.isSubCard ? 8.0 : 10.0;
                          return Container(
                            width: sz, height: sz,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: widget.color.withValues(alpha: opacity),
                              boxShadow: opacity > 0.5
                                  ? [BoxShadow(color: widget.color.withValues(alpha: opacity * 0.5), blurRadius: 5, spreadRadius: 1)]
                                  : null,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PopupMenuButton<String>(
                            icon: Icon(Icons.more_horiz_rounded, color: Colors.white54, size: widget.isSubCard ? 18 : 22),
                            padding: EdgeInsets.zero,
                            color: const Color(0xFF2C2C2E),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            onSelected: widget.onMenuSelected,
                            itemBuilder: (_) => widget.menuItems,
                          ),
                          if (widget.trailing != null) ...[const SizedBox(width: 4), widget.trailing!],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(_localPct.round().toString().padLeft(2, '0'),
                              style: TextStyle(color: Colors.white, fontSize: widget.isSubCard ? 24 : 32, fontWeight: FontWeight.w700, height: 1.0)),
                          Text('%', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: widget.isSubCard ? 12 : 16, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
