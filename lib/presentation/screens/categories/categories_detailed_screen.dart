import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/database.dart';
import '../../components/category_icon_picker.dart';
import '../../providers/category_providers.dart';
import '../../providers/dashboard_providers.dart';
import '../../providers/database_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_providers.dart';
import '../../providers/transaction_providers.dart';
import '../dashboard/portfolio_pie_chart.dart';
import '../main_shell.dart';
import 'bucket_detail_screen.dart';

class CategoriesDetailedScreen extends ConsumerStatefulWidget {
  final ValueChanged<int>? onNavigateTo;
  final bool isEmbeddedInShell;

  const CategoriesDetailedScreen({
    super.key,
    this.onNavigateTo,
    this.isEmbeddedInShell = false,
  });

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const CategoriesDetailedScreen());

  static Future<bool> showAllocationModal(BuildContext context, WidgetRef ref) async {
    final db = ref.read(databaseProvider);
    final configs = await db.select(db.allocationConfigs).get();
    final rules = await db.select(db.allocationRules).get();

    final allocations = <String, Map<String, int>>{};
    final configIds = <String?, String>{};

    for (final config in configs) {
      configIds[config.parentCategoryId] = config.id;
      allocations[config.id] = {};
    }

    for (final rule in rules) {
      if (allocations.containsKey(rule.configId)) {
        allocations[rule.configId]![rule.categoryId] = rule.percentageBasisPoints;
      }
    }

    if (!context.mounted) return false;

    bool saved = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AllocationEditorSheet(
        allocations: allocations,
        configIds: configIds,
        onSave: (newAllocations) async {
          for (final entry in newAllocations.entries) {
            if (entry.value.values.fold(0, (s, v) => s + v) == 10000) {
              await ref
                  .read(configurationServiceProvider)
                  .updateAllocations(entry.key, entry.value);
            }
          }
          ref.invalidate(categoryAllocationsProvider(null));
          ref.invalidate(dashboardStateProvider);
          ref.invalidate(allocationBreakdownProvider);
          ref.invalidate(categoryTreeProvider);
          saved = true;
        },
      ),
    );

    return saved;
  }

  @override
  ConsumerState<CategoriesDetailedScreen> createState() =>
      _CategoriesDetailedScreenState();
}

typedef BucketsScreen = CategoriesDetailedScreen;

class _CategoriesDetailedScreenState
    extends ConsumerState<CategoriesDetailedScreen> {
  static const Color dark = Color(0xFF101110);
  static const Color muted = Color(0xFF858982);
  static const Color lime = Color(0xFFB9F36B);
  static const Color bg = Color(0xFFF6F7F4);

  // configId -> { categoryId -> basisPoints }
  final Map<String, Map<String, int>> _allocations = {};
  // parentCategoryId (null=root) -> configId
  final Map<String?, String> _configIds = {};
  bool _initialized = false;
  bool _isSaving = false;

  static const Map<String, (IconData, Color, String)> _bucketMetadata = {
    'necessary': (Icons.home_rounded, Color(0xFFB9F36B), 'Everyday essentials'),
    'savings': (Icons.account_balance_wallet_rounded, Color(0xFF9DC5FF), 'Future you will thank you'),
    'backup': (Icons.shield_rounded, Color(0xFFFFC58A), 'Your safety net'),
    'giving': (Icons.favorite_rounded, Color(0xFFE6A9C5), 'Make a difference'),
    'lifestyle': (Icons.spa_rounded, Color(0xFFC3B3FF), 'Enjoy the little things'),
    'goals': (Icons.flag_rounded, Color(0xFF9DC5FF), 'Reach your targets'),
    'debt': (Icons.credit_card_rounded, Color(0xFFFF9EAA), 'Pay down debt'),
  };

  static const List<Color> _fallbackPalette = [
    Color(0xFFB9F36B),
    Color(0xFF9DC5FF),
    Color(0xFFFFC58A),
    Color(0xFFE6A9C5),
    Color(0xFFC3B3FF),
    Color(0xFF8AE0FF),
    Color(0xFFFFD28C),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _loadCurrentRules();
    });
  }

  Future<void> _loadCurrentRules() async {
    final db = ref.read(databaseProvider);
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
        newAllocations[rule.configId]![rule.categoryId] =
            rule.percentageBasisPoints;
      }
    }

    if (mounted) {
      setState(() {
        _configIds.clear();
        _configIds.addAll(newConfigIds);
        _allocations.clear();
        _allocations.addAll(newAllocations);
        _initialized = true;
      });
    }
  }

  (IconData, Color, String) _getMetadataForCategory(String name, int index) {
    final key = name.toLowerCase().trim();
    String subtitle = 'Custom category bucket';
    if (_bucketMetadata.containsKey(key)) {
      subtitle = _bucketMetadata[key]!.$3;
    } else {
      for (final entry in _bucketMetadata.entries) {
        if (key.contains(entry.key)) {
          subtitle = entry.value.$3;
          break;
        }
      }
    }
    return (
      CategoryIconHelper.getFallbackIcon(name),
      CategoryIconHelper.getCategoryColor(name, index),
      subtitle,
    );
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
    final treeAsync = ref.watch(categoryTreeProvider);
    final dashboardAsync = ref.watch(dashboardStateProvider);
    final spendingAsync = ref.watch(categorySpendingMapProvider);
    final currencySymbol = ref.watch(primaryCurrencyProvider).value ?? '₹';
    final summary = ref.watch(monthlyTransactionSummaryProvider);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 110),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _buildHeader(context),
                  const SizedBox(height: 28),
                  _buildTitle(),
                  const SizedBox(height: 22),
                  _buildSummaryCard(summary, dashboardAsync, currencySymbol),
                  const SizedBox(height: 28),
                  _buildSectionHeader(),
                  const SizedBox(height: 14),
                  ..._buildBucketList(treeAsync, dashboardAsync, spendingAsync, summary, currencySymbol),
                  const SizedBox(height: 12),
                  _buildAddBucket(context),
                ]),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: (widget.isEmbeddedInShell || widget.onNavigateTo != null)
          ? null
          : _buildBottomNavigation(context),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        const Text(
          'alloc',
          style: TextStyle(
            fontSize: 29,
            fontWeight: FontWeight.w900,
            letterSpacing: -1.7,
            color: dark,
          ),
        ),
        const Text(
          '.',
          style: TextStyle(
            fontSize: 29,
            fontWeight: FontWeight.w900,
            color: Color(0xFF79B93B),
          ),
        ),
        const Spacer(),
        _buildHeaderButton(
          icon: Icons.tune_rounded,
          onTap: () => _showAllocationManagerModal(context),
        ),
      ],
    );
  }

  Widget _buildHeaderButton({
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
          height: 40,
          width: 40,
          child: Icon(icon, size: 19, color: const Color(0xFF252923)),
        ),
      ),
    );
  }

  Widget _buildTitle() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Your buckets',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.2,
            color: dark,
          ),
        ),
        SizedBox(height: 5),
        Text(
          'Every rupee has a place.',
          style: TextStyle(fontSize: 14, color: muted),
        ),
      ],
    );
  }

  Widget _buildSummaryCard(
    MonthlyTransactionSummary summary,
    AsyncValue<DashboardState> dashboardAsync,
    String currencySymbol,
  ) {
    final now = DateTime.now();
    final monthName = DateFormat('MMMM').format(now);

    final totalBalance = dashboardAsync.value?.totalBalance ?? 0;
    // Total income for month is preferred; fallback to current internal balance
    final totalBase = summary.totalIncome > 0 ? summary.totalIncome : totalBalance;

    final breakdown = ref.watch(allocationBreakdownProvider).value ?? [];
    final rootRules = {for (final s in breakdown) s.categoryId: s.basisPoints};
    final totalBp = rootRules.isNotEmpty
        ? rootRules.values.fold(0, (s, v) => s + v)
        : (_allocations[_configIds[null]]?.values.fold(0, (s, v) => s + v) ?? 0);
    final allocatedPercentStr = totalBp > 0 ? '${(totalBp / 100).toStringAsFixed(0)}%' : '100%';
    final bucketsCount = rootRules.isNotEmpty ? rootRules.length : (dashboardAsync.value?.categoryBalances.length ?? 0);
    final bucketsCountStr = bucketsCount < 10 ? '0$bucketsCount' : '$bucketsCount';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: dark,
        borderRadius: BorderRadius.circular(24),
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
                'TOTAL ALLOCATED',
                style: TextStyle(
                  color: Color(0xFFB6B9B2),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF292D27),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  monthName,
                  style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _formatCurrency(totalBase, currencySymbol),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              _buildSummaryMetric(label: 'Buckets', value: bucketsCountStr),
              const SizedBox(width: 35),
              _buildSummaryMetric(label: 'Allocated', value: allocatedPercentStr),
              const Spacer(),
              GestureDetector(
                onTap: () => _showPieBreakdownModal(context),
                child: Container(
                  height: 38,
                  width: 38,
                  decoration: BoxDecoration(
                    color: lime,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.pie_chart_rounded,
                    color: dark,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryMetric({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFFB6B9B2)),
        ),
      ],
    );
  }

  Widget _buildSectionHeader() {
    return Row(
      children: [
        const Text(
          'All buckets',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: dark,
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: () => _showAllocationManagerModal(context),
          behavior: HitTestBehavior.opaque,
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Manage allocation',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: muted,
                ),
              ),
              SizedBox(width: 5),
              Icon(Icons.arrow_forward_rounded, size: 15, color: muted),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _buildBucketList(
    AsyncValue<List<CategoryTreeNode>> treeAsync,
    AsyncValue<DashboardState> dashboardAsync,
    AsyncValue<Map<String, int>> spendingAsync,
    MonthlyTransactionSummary summary,
    String currencySymbol,
  ) {
    return treeAsync.when(
      data: (nodes) {
        if (nodes.isEmpty) {
          return [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(21),
              ),
              child: const Center(
                child: Text(
                  'No buckets set up yet. Tap below to create your first bucket!',
                  style: TextStyle(color: muted, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ];
        }

        final breakdown = ref.watch(allocationBreakdownProvider).value ?? [];
        final rootRules = {for (final s in breakdown) s.categoryId: s.basisPoints};
        final totalBase = summary.totalIncome > 0
            ? summary.totalIncome
            : (dashboardAsync.value?.totalBalance ?? 0);

        final balancesMap = <String, int>{};
        if (dashboardAsync.value != null) {
          for (final b in dashboardAsync.value!.categoryBalances) {
            balancesMap[b.categoryId] = b.balance;
          }
        }
        final spentMap = spendingAsync.value ?? {};
        final customIcons = ref.watch(categoryIconsMapProvider).value ?? {};

        return List.generate(nodes.length, (index) {
          final node = nodes[index];
          final cat = node.entity.category;
          final (icon, color, subtitle) = _getMetadataForCategory(cat.name, index);

          final bp = rootRules[cat.id] ?? (_allocations[_configIds[null]]?[cat.id] ?? (10000 ~/ nodes.length));
          final percentageStr = '${(bp / 100).toStringAsFixed(0)}%';

          final allocatedMinor = (totalBase * bp) ~/ 10000;
          final spentMinor = spentMap[cat.id] ?? 0;
          final balanceMinor = balancesMap[cat.id] ?? (allocatedMinor - spentMinor);

          final progress = allocatedMinor > 0
              ? (spentMinor / allocatedMinor).clamp(0.0, 1.0)
              : 0.0;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildBucketCard(
              name: cat.name,
              subtitle: subtitle,
              subcategoriesCount: node.children.length,
              percentage: percentageStr,
              allocated: _formatCurrency(allocatedMinor, currencySymbol),
              spent: _formatCurrency(spentMinor, currencySymbol),
              remaining: _formatCurrency(balanceMinor, currencySymbol),
              progress: progress,
              icon: icon,
              rawIcon: customIcons[cat.id],
              color: color,
              onTap: () async {
                await Navigator.of(context).push(
                  BucketDetailScreen.route(
                    node: node,
                    color: color,
                    icon: icon,
                    subtitle: subtitle,
                    percentageBasisPoints: bp,
                  ),
                );
                // Refresh rules and tree upon returning
                await _loadCurrentRules();
                ref.invalidate(categoryIconsMapProvider);
                ref.invalidate(categoryTreeProvider);
                ref.invalidate(dashboardStateProvider);
              },
            ),
          );
        });
      },
      loading: () => [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(child: CircularProgressIndicator(color: dark, strokeWidth: 2)),
        ),
      ],
      error: (e, _) => [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Text('Error loading buckets: $e', style: const TextStyle(color: Colors.redAccent)),
        ),
      ],
    );
  }

  Widget _buildBucketCard({
    required String name,
    required String subtitle,
    int subcategoriesCount = 0,
    required String percentage,
    required String allocated,
    required String spent,
    required String remaining,
    required double progress,
    required IconData icon,
    String? rawIcon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Container(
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
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(21),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(21),
          child: Padding(
            padding: const EdgeInsets.all(17),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      height: 43,
                      width: 43,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: CategoryIconHelper.buildWidget(
                          rawIcon: rawIcon,
                          categoryName: name,
                          fallbackIcon: icon,
                          size: 21,
                          color: const Color(0xFF252923),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  name,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF171A16),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (subcategoriesCount > 0) ...[
                                const SizedBox(width: 7),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F3EE),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: const Color(0xFFE4E6DF)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.account_tree_outlined,
                                        size: 10,
                                        color: muted,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '$subcategoriesCount ${subcategoriesCount == 1 ? 'sub' : 'subs'}',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: dark,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF858982),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F4EF),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        percentage,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF252923),
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFF9A9E97),
                    ),
                  ],
                ),
                const SizedBox(height: 19),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildAmountColumn(label: 'ALLOCATED', value: allocated),
                    _buildAmountColumn(label: 'SPENT', value: spent),
                    _buildAmountColumn(
                      label: 'REMAINING',
                      value: remaining,
                      alignEnd: true,
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFF0F1ED),
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAmountColumn({
    required String label,
    required String value,
    bool alignEnd = false,
  }) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 9,
            letterSpacing: 0.6,
            fontWeight: FontWeight.w700,
            color: Color(0xFF92968F),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: Color(0xFF20231E),
          ),
        ),
      ],
    );
  }

  Widget _buildAddBucket(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showAddBucketDialog(context),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 17),
          decoration: BoxDecoration(
            color: Colors.transparent,
            border: Border.all(color: const Color(0xFFD9DDD5)),
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_rounded, size: 19, color: dark),
              SizedBox(width: 8),
              Text(
                'Create a new bucket',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: dark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavigation(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFECEEE9), width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(
                icon: Icons.home_outlined,
                label: 'Home',
                active: false,
                onTap: () => MainShell.switchToTab(context, 0, onNavigateTo: widget.onNavigateTo),
              ),
              _buildNavItem(
                icon: Icons.receipt_long_outlined,
                label: 'Activity',
                active: false,
                onTap: () => MainShell.switchToTab(context, 1, onNavigateTo: widget.onNavigateTo),
              ),
              _buildNavItem(
                icon: Icons.pie_chart_rounded,
                label: 'Buckets',
                active: true,
                onTap: () {},
              ),
              _buildNavItem(
                icon: Icons.flag_outlined,
                label: 'Goals',
                active: false,
                onTap: () => MainShell.switchToTab(context, 3, onNavigateTo: widget.onNavigateTo),
              ),
              _buildNavItem(
                icon: Icons.person_outline_rounded,
                label: 'Profile',
                active: false,
                onTap: () => MainShell.switchToTab(context, 4, onNavigateTo: widget.onNavigateTo),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    final color = active ? const Color(0xFF20231E) : const Color(0xFF999D96);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 21),
          const SizedBox(height: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: active ? FontWeight.w800 : FontWeight.w500,
              color: color,
            ),
          ),
          if (active) ...[
            const SizedBox(height: 4),
            Container(
              height: 3,
              width: 15,
              decoration: BoxDecoration(
                color: lime,
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ─── Interactive Modals & Sheets ───────────────────────────────────────────

  void _showAddBucketDialog(BuildContext context) {
    final controller = TextEditingController();
    String? selectedIcon;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            'Create a new bucket',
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
                        hintText: 'Bucket name (e.g. Travel)',
                        hintStyle: const TextStyle(color: muted, fontSize: 14),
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
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
              onPressed: () async {
                final text = controller.text.trim();
                if (text.isEmpty) return;
                Navigator.pop(ctx);
                try {
                  await ref.read(configurationServiceProvider).addCategory(text, icon: selectedIcon);
                  ref.invalidate(categoryIconsMapProvider);
                  ref.invalidate(categoryTreeProvider);
                  ref.invalidate(dashboardStateProvider);
                  await _loadCurrentRules();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Bucket "$text" created successfully!'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                    );
                  }
                }
              },
              child: const Text('Create', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAllocationManagerModal(BuildContext context) async {
    final saved = await CategoriesDetailedScreen.showAllocationModal(context, ref);
    if (saved) {
      await _loadCurrentRules();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Allocation rules updated successfully!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showPieBreakdownModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        final dashboard = ref.read(dashboardStateProvider).value;
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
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
              const SizedBox(height: 18),
              const Text(
                'Allocation Breakdown',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: dark),
              ),
              const SizedBox(height: 16),
              if (dashboard != null)
                PortfolioBreakdownSection(
                  categories: dashboard.categoryBalances,
                  totalBalance: dashboard.totalBalance,
                )
              else
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Loading allocation data...', style: TextStyle(color: muted)),
                ),
            ],
          ),
        );
      },
    );
  }

  void _showBucketDetailsSheet(
    CategoryTreeNode node,
    Color color,
    IconData icon,
    String currencySymbol, {
    String? rawIcon,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        final cat = node.entity.category;
        final children = node.children;

        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Container(
                    height: 44,
                    width: 44,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: CategoryIconHelper.buildWidget(
                      rawIcon: rawIcon,
                      categoryName: cat.name,
                      fallbackIcon: icon,
                      size: 22,
                      color: const Color(0xFF252923),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cat.name,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: dark),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          node.entity.isSpendable ? 'Spendable Bucket' : 'Container Bucket',
                          style: const TextStyle(fontSize: 11, color: muted, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (children.isNotEmpty) ...[
                const SizedBox(height: 22),
                const Text(
                  'Subcategories',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: dark),
                ),
                const SizedBox(height: 10),
                ...children.map((child) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.subdirectory_arrow_right_rounded, size: 16, color: muted),
                        const SizedBox(width: 10),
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
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: Color(0xFFD9DDD5)),
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                        _showAddSubcategoryDialog(cat.id, cat.name);
                      },
                      icon: const Icon(Icons.add_rounded, size: 18, color: dark),
                      label: const Text('Add Subcategory', style: TextStyle(color: dark, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAddSubcategoryDialog(String parentId, String parentName) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'New subcategory in $parentName',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: dark),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(fontWeight: FontWeight.w600, color: dark),
          decoration: InputDecoration(
            hintText: 'Subcategory name',
            hintStyle: const TextStyle(color: muted, fontSize: 14),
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
                await ref.read(configurationServiceProvider).addCategory(text, parentId: parentId);
                ref.invalidate(categoryTreeProvider);
                ref.invalidate(dashboardStateProvider);
                await _loadCurrentRules();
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

  void _showMoreOptionsMenu(BuildContext context) {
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
                leading: const Icon(Icons.tune_rounded, color: dark),
                title: const Text('Manage Allocations', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Adjust bucket distribution percentages'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showAllocationManagerModal(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.pie_chart_outline_rounded, color: dark),
                title: const Text('View Allocation Pie Chart', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Visual representation of your money distribution'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showPieBreakdownModal(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.add_rounded, color: dark),
                title: const Text('Add New Bucket', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Create a new money bucket'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showAddBucketDialog(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Modal Sheet for Dragging & Updating Allocation Percentages ───────────────

class AllocationEditorSheet extends StatefulWidget {
  final Map<String, Map<String, int>> allocations;
  final Map<String?, String> configIds;
  final Future<void> Function(Map<String, Map<String, int>>) onSave;

  const AllocationEditorSheet({
    super.key,
    required this.allocations,
    required this.configIds,
    required this.onSave,
  });

  @override
  State<AllocationEditorSheet> createState() => _AllocationEditorSheetState();
}

class _AllocationEditorSheetState extends State<AllocationEditorSheet> {
  static const Color dark = Color(0xFF101110);
  static const Color lime = Color(0xFFB9F36B);

  late Map<String, Map<String, int>> _workingAllocations;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _workingAllocations = widget.allocations.map(
      (k, v) => MapEntry(k, Map<String, int>.from(v)),
    );
  }

  int get _totalBasisPoints {
    final rootConfigId = widget.configIds[null];
    if (rootConfigId == null) return 0;
    final rootRules = _workingAllocations[rootConfigId] ?? {};
    return rootRules.values.fold(0, (s, v) => s + v);
  }

  bool get _isValid => _totalBasisPoints == 10000;

  @override
  Widget build(BuildContext context) {
    final rootConfigId = widget.configIds[null];
    final rootRules = rootConfigId != null ? (_workingAllocations[rootConfigId] ?? {}) : <String, int>{};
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
          const SizedBox(height: 18),
          Row(
            children: [
              const Text(
                'Manage Allocation',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: dark,
                ),
              ),
              const Spacer(),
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
            'Adjust the percentage sliders so that all buckets total exactly 100%.',
            style: TextStyle(fontSize: 12, color: Color(0xFF858982)),
          ),
          const SizedBox(height: 20),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: rootRules.keys.map((catId) {
                final bp = rootRules[catId] ?? 0;
                final pct = bp / 100;

                return Consumer(
                  builder: (ctx, ref, _) {
                    final categories = ref.watch(allCategoriesWithAccountsProvider).value ?? [];
                    final catName = categories.where((c) => c.category.id == catId).firstOrNull?.category.name ?? catId;
                    final customIcons = ref.watch(categoryIconsMapProvider).value ?? {};
                    final rawIcon = customIcons[catId];
                    final fallbackIcon = CategoryIconHelper.getFallbackIcon(catName);

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              height: 28,
                              width: 28,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF2F4EE),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              alignment: Alignment.center,
                              child: CategoryIconHelper.buildWidget(
                                rawIcon: rawIcon,
                                categoryName: catName,
                                fallbackIcon: fallbackIcon,
                                size: 16,
                                color: dark,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                catName,
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: dark),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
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
                                rootRules[catId] = (val * 100).round();
                              });
                            },
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                    );
                  },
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
                      Navigator.pop(context);
                      await widget.onSave(_workingAllocations);
                    }
                  : null,
              child: _isSaving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text(
                      'Save Allocations',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
