import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  SwipeActionWidget
//  • Drag RIGHT  → Income
//  • Drag LEFT   → Expense
//  • Tap center  → Transfer
// ─────────────────────────────────────────────────────────────────────────────

class SwipeActionWidget extends StatefulWidget {
  final VoidCallback onIncome;
  final VoidCallback onExpense;
  final VoidCallback onTransfer;

  const SwipeActionWidget({
    super.key,
    required this.onIncome,
    required this.onExpense,
    required this.onTransfer,
  });

  @override
  State<SwipeActionWidget> createState() => _SwipeActionWidgetState();
}

class _SwipeActionWidgetState extends State<SwipeActionWidget>
    with TickerProviderStateMixin {
  static const double _threshold = 120.0;
  static const double _maxDrag = _threshold * 1.5; // 180 px

  double _dragValue = 0.0;
  bool _actionFired = false;

  // Spring-back animation
  late final AnimationController _snapCtrl;
  late Animation<double> _snapAnim;

  // Shimmer animation (continuous)
  late final AnimationController _shimmerCtrl;

  @override
  void initState() {
    super.initState();

    _snapCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _snapAnim = Tween<double>(begin: 0, end: 0).animate(
      CurvedAnimation(parent: _snapCtrl, curve: Curves.easeOutBack),
    );
    _snapCtrl.addListener(() {
      setState(() => _dragValue = _snapAnim.value);
    });

    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    // 2 s animation, 1 s pause → repeat
    _shimmerCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        Future.delayed(const Duration(milliseconds: 1000), () {
          if (mounted) _shimmerCtrl.forward(from: 0);
        });
      }
    });
    _shimmerCtrl.forward();
  }

  @override
  void dispose() {
    _snapCtrl.dispose();
    _shimmerCtrl.dispose();
    super.dispose();
  }

  // ── Gesture handlers ────────────────────────────────────────────────────────

  void _onDragUpdate(DragUpdateDetails d) {
    if (_snapCtrl.isAnimating) _snapCtrl.stop();
    setState(() {
      _dragValue = (_dragValue + d.delta.dx).clamp(-_maxDrag, _maxDrag);
    });

    // Trigger haptic once per swipe when threshold is crossed
    if (!_actionFired && _dragValue.abs() >= _threshold) {
      HapticFeedback.heavyImpact();
      _actionFired = true;
    }
    if (_dragValue.abs() < _threshold) {
      _actionFired = false;
    }
  }

  void _onDragEnd(DragEndDetails _) {
    if (_dragValue >= _threshold) {
      widget.onIncome();
    } else if (_dragValue <= -_threshold) {
      widget.onExpense();
    }
    _snapBack();
  }

  void _snapBack() {
    _snapAnim = Tween<double>(begin: _dragValue, end: 0).animate(
      CurvedAnimation(parent: _snapCtrl, curve: Curves.easeOutBack),
    );
    _snapCtrl.forward(from: 0);
    _actionFired = false;
  }

  // ── Build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final progress = (_dragValue / _threshold).clamp(-1.0, 1.0);
    final absProgress = progress.abs();

    // Handle appearance
    final handleColor = isDark ? Colors.white : Colors.black;
    final iconColor = isDark ? Colors.black : Colors.white;

    IconData handleIcon = Icons.swap_horiz_rounded;
    if (_dragValue > 20) handleIcon = Icons.chevron_right_rounded;
    if (_dragValue < -20) handleIcon = Icons.chevron_left_rounded;

    return SizedBox(
      height: 75,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // ── Pill background ──
          Positioned.fill(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 50),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(38),
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.black.withValues(alpha: 0.06),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.2)
                      : Colors.black.withValues(alpha: 0.1),
                  width: 1.5,
                ),
              ),
            ),
          ),

          // ── Income gradient reveal (right drag) ──
          if (progress > 0)
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(38),
                child: Opacity(
                  opacity: absProgress,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0x3310B981), // 20% green
                          Color(0x9910B981), // 60% green
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // ── Expense gradient reveal (left drag) ──
          if (progress < 0)
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(38),
                child: Opacity(
                  opacity: absProgress,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0x99EF4444), // 60% red
                          Color(0x33EF4444), // 20% red
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // ── INCOME label (fades in when dragging right) ──
          if (progress > 0)
            Positioned(
              right: 22,
              child: Opacity(
                opacity: absProgress,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add_rounded, color: Color(0xFF10B981), size: 18),
                    const SizedBox(width: 4),
                    Text(
                      'INCOME',
                      style: TextStyle(
                        color: const Color(0xFF10B981),
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // ── EXPENSE label (fades in when dragging left) ──
          if (progress < 0)
            Positioned(
              left: 22,
              child: Opacity(
                opacity: absProgress,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'EXPENSE',
                      style: TextStyle(
                        color: const Color(0xFFEF4444),
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.remove_rounded, color: Color(0xFFEF4444), size: 18),
                  ],
                ),
              ),
            ),

          // ── Center shimmer text (fades as user drags) ──
          if (absProgress < 0.9)
            Opacity(
              opacity: (1 - absProgress * 1.2).clamp(0.0, 1.0),
              child: _ShimmerText(
                text: 'Swipe to Add Transaction',
                controller: _shimmerCtrl,
                isDark: isDark,
              ),
            ),

          // ── Draggable handle ──
          Transform.translate(
            offset: Offset(_dragValue, 0),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: _onDragUpdate,
              onHorizontalDragEnd: _onDragEnd,
              onTap: widget.onTransfer,
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: handleColor,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 120),
                  child: Icon(
                    handleIcon,
                    key: ValueKey(handleIcon),
                    size: 30,
                    color: iconColor,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Shimmer text using ShaderMask + LinearGradient sweep
// ─────────────────────────────────────────────────────────────────────────────

class _ShimmerText extends AnimatedWidget {
  final String text;
  final bool isDark;

  const _ShimmerText({
    required this.text,
    required AnimationController controller,
    required this.isDark,
  }) : super(listenable: controller);

  @override
  Widget build(BuildContext context) {
    final anim = listenable as AnimationController;
    final shimmerX = anim.value * 2.0 - 0.5; // sweeps from -0.5 to 1.5

    final baseColor = isDark
        ? Colors.white.withValues(alpha: 0.4)
        : Colors.black.withValues(alpha: 0.35);
    final brightColor = isDark
        ? Colors.white.withValues(alpha: 0.9)
        : Colors.black.withValues(alpha: 0.75);

    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment(shimmerX - 0.6, 0),
        end: Alignment(shimmerX + 0.6, 0),
        colors: [baseColor, brightColor, baseColor],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(bounds),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

