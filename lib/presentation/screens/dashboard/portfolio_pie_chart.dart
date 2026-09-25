import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/dashboard_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../components/app_balance_display.dart';
import '../categories/categories_detailed_screen.dart';

Color getCategoryColor(int index) {
  const colors = [
    Color(0xFF6366F1), // Indigo
    Color(0xFF10B981), // Emerald
    Color(0xFFF59E0B), // Amber
    Color(0xFFEF4444), // Red
    Color(0xFF8B5CF6), // Purple
    Color(0xFFEC4899), // Pink
  ];
  return colors[index % colors.length];
}

// ─── Unified slice model for the painter ─────────────────────────────────────

/// Internal model so the painter works identically whether rendering balance
/// proportions or allocation proportions.
class _PieSlice {
  final String categoryId;
  final String categoryName;
  final double proportion; // 0.0–1.0

  const _PieSlice({
    required this.categoryId,
    required this.categoryName,
    required this.proportion,
  });
}

// ─── Section widget ───────────────────────────────────────────────────────────

class PortfolioBreakdownSection extends ConsumerStatefulWidget {
  final List<CategoryBalance> categories;
  final int totalBalance;

  const PortfolioBreakdownSection(
      {super.key, required this.categories, required this.totalBalance});

  @override
  ConsumerState<PortfolioBreakdownSection> createState() =>
      _PortfolioBreakdownSectionState();
}

class _PortfolioBreakdownSectionState
    extends ConsumerState<PortfolioBreakdownSection>
    with TickerProviderStateMixin {
  int _selectedIndex = 0;

  late AnimationController _appearController;
  late Animation<double> _appearAnimation;

  late AnimationController _popController;

  @override
  void initState() {
    super.initState();
    _appearController = AnimationController(
        vsync: this, duration: const Duration(seconds: 2));
    _appearAnimation = CurvedAnimation(
        parent: _appearController, curve: Curves.easeInOutCubic);
    _appearController.forward();

    _popController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 300), value: 1.0);
  }

  @override
  void dispose() {
    _appearController.dispose();
    _popController.dispose();
    super.dispose();
  }

  void _handleSelection(int index) {
    if (_selectedIndex == index) return;
    setState(() {
      _selectedIndex = index;
      _popController.forward(from: 0.0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Determine which data to show: real balances or allocation fallback
    final hasRealBalances =
        widget.totalBalance > 0 || widget.categories.any((c) => c.balance > 0);

    if (hasRealBalances) {
      // ── Normal mode: balance-based ──
      final activeCategories = widget.categories.isNotEmpty
          ? widget.categories
          : <CategoryBalance>[];
      if (activeCategories.isEmpty) return const SizedBox();

      final safeSelected = _selectedIndex.clamp(0, activeCategories.length - 1);
      if (safeSelected != _selectedIndex) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _selectedIndex = safeSelected);
        });
      }

      final slices = activeCategories
          .map((c) => _PieSlice(
                categoryId: c.categoryId,
                categoryName: c.categoryName,
                proportion: widget.totalBalance > 0
                    ? c.balance / widget.totalBalance
                    : 0.0,
              ))
          .toList();

      return _buildSection(
        isDark: isDark,
        slices: slices,
        safeSelected: safeSelected,
        centerLabel: activeCategories[safeSelected].categoryName,
        centerValueWidget: AppBalanceDisplay(
          minorUnits: activeCategories[safeSelected].balance,
          valueStyle: TextStyle(
            fontFamily: 'Outfit',
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
        centerSubLabel:
            '${((slices[safeSelected].proportion) * 100).toStringAsFixed(1)}%',
        isAllocationMode: false,
      );
    } else {
      // ── Allocation fallback mode ──
      final allocAsync = ref.watch(allocationBreakdownProvider);

      return allocAsync.when(
        loading: () => const SizedBox(height: 60),
        error: (_, __) => const SizedBox(),
        data: (allocSlices) {
          if (allocSlices.isEmpty) return const SizedBox();

          final totalBp =
              allocSlices.fold(0, (sum, s) => sum + s.basisPoints);
          if (totalBp == 0) return const SizedBox();

          final slices = allocSlices
              .map((s) => _PieSlice(
                    categoryId: s.categoryId,
                    categoryName: s.categoryName,
                    proportion: s.basisPoints / totalBp,
                  ))
              .toList();

          final safeSelected =
              _selectedIndex.clamp(0, slices.length - 1);

          final selectedPct =
              (slices[safeSelected].proportion * 100).round();

          return _buildSection(
            isDark: isDark,
            slices: slices,
            safeSelected: safeSelected,
            centerLabel: slices[safeSelected].categoryName,
            centerValueWidget: Text(
              '$selectedPct%',
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 32,
                fontWeight: FontWeight.w900,
                color: getCategoryColor(safeSelected),
              ),
            ),
            centerSubLabel: 'allocation',
            isAllocationMode: true,
          );
        },
      );
    }
  }

  Widget _buildSection({
    required bool isDark,
    required List<_PieSlice> slices,
    required int safeSelected,
    required String centerLabel,
    required Widget centerValueWidget,
    required String centerSubLabel,
    required bool isAllocationMode,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Categories Breakdown',
                    style: TextStyle(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.9)
                          : context.appColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (isAllocationMode)
                    Text(
                      'Showing allocation • no transactions yet',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.4)
                            : context.appColors.textSecondary,
                      ),
                    ),
                ],
              ),
              IconButton(
                icon: Icon(Icons.arrow_forward_ios_rounded,
                    size: 18,
                    color: isDark ? Colors.white54 : Colors.black54),
                onPressed: () {
                  Navigator.of(context)
                      .push(CategoriesDetailedScreen.route());
                },
              ),
            ],
          ),
          const SizedBox(height: 24),

          Center(
            child: SizedBox(
              width: 280,
              height: 280,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanDown: (details) {
                  const center = Offset(140.0, 140.0);
                  final position = details.localPosition;

                  final dx = position.dx - center.dx;
                  final dy = position.dy - center.dy;
                  final distance = sqrt(dx * dx + dy * dy);

                  final angle = atan2(dy, dx);
                  final normalizedAngle =
                      angle < 0 ? angle + 2 * pi : angle;
                  final adjustedAngle =
                      (normalizedAngle + pi / 2) % (2 * pi);

                  const outerRadius = 140.0;
                  final innerRadius = outerRadius * 0.81;

                  if (distance > innerRadius && distance < outerRadius) {
                    const gapAngle = 0.22;
                    final totalGapSize = gapAngle * slices.length;
                    final adjustmentFactor =
                        (2 * pi - totalGapSize) / (2 * pi);
                    double currentAngle = 0;

                    for (int i = 0; i < slices.length; i++) {
                      final sweepAngle =
                          2 * pi * slices[i].proportion * adjustmentFactor;

                      if (adjustedAngle >= currentAngle &&
                          adjustedAngle <= currentAngle + sweepAngle) {
                        _handleSelection(i);
                        return;
                      }

                      currentAngle += sweepAngle + gapAngle;
                    }
                  }
                },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedBuilder(
                      animation: Listenable.merge(
                          [_appearAnimation, _popController]),
                      builder: (context, child) {
                        return CustomPaint(
                          size: const Size(280, 280),
                          painter: _UnifiedPieChartPainter(
                            slices: slices,
                            selectedIndex: safeSelected,
                            appearProgress: _appearAnimation.value,
                            popProgress: CurvedAnimation(
                                    parent: _popController,
                                    curve: Curves.easeOutBack)
                                .value,
                            isDark: isDark,
                          ),
                        );
                      },
                    ),

                    _CenterGlassOverlay(
                      label: centerLabel,
                      valueWidget: centerValueWidget,
                      subLabel: centerSubLabel,
                      colorIndex: safeSelected,
                      isDark: isDark,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Unified Painter ─────────────────────────────────────────────────────────

class _UnifiedPieChartPainter extends CustomPainter {
  final List<_PieSlice> slices;
  final int? selectedIndex;
  final double appearProgress;
  final double popProgress;
  final bool isDark;

  _UnifiedPieChartPainter({
    required this.slices,
    required this.selectedIndex,
    required this.appearProgress,
    required this.popProgress,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final innerRadius = radius * 0.81;
    final strokeWidth = radius - innerRadius;

    final holePaint = Paint()
      ..color = isDark ? const Color(0xFF1E1E1E) : Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, innerRadius, holePaint);

    double startAngle = -pi / 2;

    const double gapAngle = 0.22;
    final totalGapSize = gapAngle * slices.length;
    final adjustmentFactor = (2 * pi - totalGapSize) / (2 * pi);

    for (int i = 0; i < slices.length; i++) {
      final slice = slices[i];
      final double targetSweep =
          2 * pi * slice.proportion * adjustmentFactor;
      final double sliceSweep = targetSweep * appearProgress;

      final isSelected = selectedIndex == i;
      final color = getCategoryColor(i);

      final currentStrokeWidth = isSelected
          ? strokeWidth + (strokeWidth * 0.2 * popProgress)
          : strokeWidth;

      final paint = Paint()
        ..color = color.withValues(alpha: isSelected ? 1.0 : 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = currentStrokeWidth
        ..strokeCap = StrokeCap.round;

      Offset sliceCenter = center;
      if (isSelected) {
        final midAngle = startAngle + (sliceSweep / 2);
        final popDistance = 14.0 * popProgress;
        sliceCenter = Offset(
          center.dx + cos(midAngle) * popDistance,
          center.dy + sin(midAngle) * popDistance,
        );

        final glowPaint = Paint()
          ..color = color.withValues(alpha: 0.2 * popProgress)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth * 1.6
          ..strokeCap = StrokeCap.round;

        canvas.drawArc(
          Rect.fromCircle(
              center: sliceCenter,
              radius: radius - (currentStrokeWidth / 2)),
          startAngle,
          sliceSweep,
          false,
          glowPaint,
        );
      }

      if (sliceSweep > 0) {
        canvas.drawArc(
          Rect.fromCircle(
              center: sliceCenter,
              radius: radius - (currentStrokeWidth / 2)),
          startAngle,
          sliceSweep,
          false,
          paint,
        );
      }

      startAngle += sliceSweep + (gapAngle * appearProgress);
    }
  }

  @override
  bool shouldRepaint(covariant _UnifiedPieChartPainter oldDelegate) {
    return oldDelegate.appearProgress != appearProgress ||
        oldDelegate.popProgress != popProgress ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.isDark != isDark;
  }
}

// ─── Center glass overlay ─────────────────────────────────────────────────────

class _CenterGlassOverlay extends StatelessWidget {
  final String label;
  final Widget valueWidget;
  final String subLabel;
  final int? colorIndex;
  final bool isDark;

  const _CenterGlassOverlay({
    required this.label,
    required this.valueWidget,
    required this.subLabel,
    required this.colorIndex,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: 170,
          height: 170,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDark
                ? Colors.black.withValues(alpha: 0.4)
                : Colors.white.withValues(alpha: 0.6),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.1),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: valueWidget,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subLabel,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colorIndex != null
                      ? getCategoryColor(colorIndex!)
                      : (isDark ? Colors.white54 : Colors.black38),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Kept for any external usages ────────────────────────────────────────────

/// Legacy painter alias — now delegates to _UnifiedPieChartPainter.
/// Kept to avoid breaking any files that may import it by name.
class ImprovedPieChartPainter extends _UnifiedPieChartPainter {
  ImprovedPieChartPainter({
    required List<CategoryBalance> categories,
    required int totalBalance,
    required int? selectedIndex,
    required double appearProgress,
    required double popProgress,
    required bool isDark,
  }) : super(
          slices: totalBalance > 0
              ? categories
                  .map((c) => _PieSlice(
                        categoryId: c.categoryId,
                        categoryName: c.categoryName,
                        proportion: c.balance / totalBalance,
                      ))
                  .toList()
              : categories
                  .map((c) => _PieSlice(
                        categoryId: c.categoryId,
                        categoryName: c.categoryName,
                        proportion: categories.isEmpty
                            ? 0.0
                            : 1.0 / categories.length,
                      ))
                  .toList(),
          selectedIndex: selectedIndex,
          appearProgress: appearProgress,
          popProgress: popProgress,
          isDark: isDark,
        );
}

/// Legacy overlay alias.
class CenterGlassOverlay extends StatelessWidget {
  final CategoryBalance? selectedCategory;
  final int totalBalance;
  final int? colorIndex;
  final bool isDark;

  const CenterGlassOverlay({
    super.key,
    required this.selectedCategory,
    required this.totalBalance,
    required this.colorIndex,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return _CenterGlassOverlay(
      label: selectedCategory?.categoryName ?? 'Total',
      valueWidget: AppBalanceDisplay(
        minorUnits: selectedCategory?.balance ?? totalBalance,
        valueStyle: TextStyle(
          fontFamily: 'Outfit',
          fontSize: 26,
          fontWeight: FontWeight.w900,
          color: isDark ? Colors.white : Colors.black87,
        ),
      ),
      subLabel: selectedCategory != null && totalBalance > 0
          ? '${((selectedCategory!.balance / totalBalance) * 100).toStringAsFixed(1)}%'
          : '',
      colorIndex: colorIndex,
      isDark: isDark,
    );
  }
}

class CategoryLegendChip extends StatelessWidget {
  final String name;
  final String percent;
  final Color color;
  final bool isSelected;
  final bool isDark;

  const CategoryLegendChip({
    super.key,
    required this.name,
    required this.percent,
    required this.color,
    required this.isSelected,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 58,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: isSelected
            ? color.withValues(alpha: 0.15)
            : (isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade100),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? color : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            name,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 9,
              fontWeight:
                  isSelected ? FontWeight.w600 : FontWeight.normal,
              color: isDark ? Colors.white : Colors.black87,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            percent,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 8,
              color: isDark ? Colors.white54 : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }
}
