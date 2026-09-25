import 'package:flutter/material.dart';

/// Responsive dimension tokens derived from the device's screen size.
///
/// Usage: `context.dims.amountFontSize`, `context.dims.sectionSpacing`, etc.
///
/// All values are calculated once per build using [MediaQuery] and clamped
/// between sensible min/max values so the UI never looks broken on either
/// very small (< 600pt) or very large (> 900pt) screens.
class AppDimensions {
  /// The raw logical-pixel height of the current screen.
  final double screenHeight;

  /// The raw logical-pixel width of the current screen.
  final double screenWidth;

  const AppDimensions._({
    required this.screenHeight,
    required this.screenWidth,
  });

  factory AppDimensions.of(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return AppDimensions._(screenHeight: size.height, screenWidth: size.width);
  }

  // ─── Font Sizes ────────────────────────────────────────────────────────────

  /// Hero amount display (numpad entry screens).
  /// Scales from 40pt (small) to 80pt (large).
  double get amountFontSize => (screenHeight * 0.08).clamp(40.0, 80.0);

  /// Large heading on dashboard / statistics.
  /// Scales from 36pt to 56pt.
  double get heroFontSize => (screenHeight * 0.065).clamp(36.0, 56.0);

  /// Standard body text scale factor relative to screen.
  /// Use this when you need body/label text to adapt to very small screens.
  double get bodyFontSize => (screenHeight * 0.018).clamp(12.0, 16.0);

  // ─── Spacing ───────────────────────────────────────────────────────────────

  /// Primary section gap (between major content blocks).
  /// Scales from 12pt to 32pt.
  double get sectionSpacing => (screenHeight * 0.025).clamp(12.0, 32.0);

  /// Tighter inner spacing (between related elements).
  /// Scales from 6pt to 16pt.
  double get innerSpacing => (screenHeight * 0.012).clamp(6.0, 16.0);

  /// Horizontal screen padding.
  /// Scales from 16pt to 24pt.
  double get horizontalPadding => (screenWidth * 0.06).clamp(16.0, 24.0);

  /// Vertical padding for buttons / bottom CTAs.
  /// Scales from 12pt to 24pt.
  double get buttonPadding => (screenHeight * 0.022).clamp(12.0, 24.0);

  /// Card padding (inside cards/containers).
  /// Scales from 12pt to 20pt.
  double get cardPadding => (screenHeight * 0.018).clamp(12.0, 20.0);

  // ─── Component Sizes ───────────────────────────────────────────────────────

  /// Height of numpad buttons.
  /// Scales from 48pt to 72pt.
  double get numpadButtonHeight => (screenHeight * 0.075).clamp(48.0, 72.0);

  /// Font size for numpad digit labels.
  /// Scales from 22pt to 34pt.
  double get numpadFontSize => (screenHeight * 0.03).clamp(22.0, 34.0);

  /// Row gap between numpad rows.
  /// Scales from 4pt to 14pt.
  double get numpadRowSpacing => (screenHeight * 0.008).clamp(4.0, 14.0);

  /// Height of the swipe entry control on the dashboard.
  /// Scales from 56pt to 72pt.
  double get swipeControlHeight => (screenHeight * 0.075).clamp(56.0, 72.0);

  /// Icon size for standard action icons.
  /// Scales from 18pt to 26pt.
  double get iconSize => (screenHeight * 0.028).clamp(18.0, 26.0);

  /// Standard rounded corner radius for cards.
  /// Scales from 10pt to 18pt.
  double get cardRadius => (screenHeight * 0.016).clamp(10.0, 18.0);

  // ─── Screen Category Helpers ───────────────────────────────────────────────

  /// True when running on a compact (small) screen (height < 700pt).
  bool get isSmallScreen => screenHeight < 700;

  /// True when running on a large screen (height > 850pt).
  bool get isLargeScreen => screenHeight > 850;
}

extension AppDimensionsBuildContextExt on BuildContext {
  AppDimensions get dims => AppDimensions.of(this);
}
