import 'package:flutter/material.dart';

/// Modern "Indigo Dark" design system.
///
/// Palette:
///   Background  #0D0D14  — near-black with cool blue undertone
///   Surface     #13131E  — slightly lighter card surfaces
///   Elevated    #1C1C2E  — raised panels / bottom sheets
///   Accent      #7C6FFB  — electric indigo (buttons, highlights)
///   Income      #00D4A8  — vivid teal-green
///   Expense     #FF6B6B  — warm coral-red
///   Warning     #FFB547  — amber
///   Error       #FF4D4D  — bright red
class AppColorsExtension extends ThemeExtension<AppColorsExtension> {
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color textPrimary;
  final Color textSecondary;
  final Color textDisabled;
  final Color primaryAction;
  final Color actionDisabled;
  final Color border;
  final Color income;
  final Color expense;
  final Color warning;
  final Color error;

  // Extra semantic tokens for the modern UI
  final Color accentGlow;   // subtle glow behind accent elements
  final Color cardGradientStart;
  final Color cardGradientEnd;

  const AppColorsExtension({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.textPrimary,
    required this.textSecondary,
    required this.textDisabled,
    required this.primaryAction,
    required this.actionDisabled,
    required this.border,
    required this.income,
    required this.expense,
    required this.warning,
    required this.error,
    required this.accentGlow,
    required this.cardGradientStart,
    required this.cardGradientEnd,
  });

  // ── Dark Theme (primary) ──────────────────────────────────────────────────
  factory AppColorsExtension.dark() {
    return const AppColorsExtension(
      background:        Color(0xFF0D0D14),
      surface:           Color(0xFF13131E),
      surfaceElevated:   Color(0xFF1C1C2E),
      textPrimary:       Color(0xFFF0EEFF),
      textSecondary:     Color(0xFF8B88AA),
      textDisabled:      Color(0xFF3E3D54),
      primaryAction:     Color(0xFF7C6FFB),
      actionDisabled:    Color(0xFF2A2940),
      border:            Color(0xFF252438),
      income:            Color(0xFF00D4A8),
      expense:           Color(0xFFFF6B6B),
      warning:           Color(0xFFFFB547),
      error:             Color(0xFFFF4D4D),
      accentGlow:        Color(0x337C6FFB),
      cardGradientStart: Color(0xFF1E1B3A),
      cardGradientEnd:   Color(0xFF13131E),
    );
  }

  // ── Light Theme ───────────────────────────────────────────────────────────
  factory AppColorsExtension.light() {
    return const AppColorsExtension(
      background:        Color(0xFFF5F4FF),
      surface:           Color(0xFFFFFFFF),
      surfaceElevated:   Color(0xFFEEECFF),
      textPrimary:       Color(0xFF0E0D1E),
      textSecondary:     Color(0xFF6B68A0),
      textDisabled:      Color(0xFFBBB9DC),
      primaryAction:     Color(0xFF7C6FFB),
      actionDisabled:    Color(0xFFDAD8FF),
      border:            Color(0xFFE2E0FF),
      income:            Color(0xFF00A886),
      expense:           Color(0xFFE84545),
      warning:           Color(0xFFE8960A),
      error:             Color(0xFFE84545),
      accentGlow:        Color(0x227C6FFB),
      cardGradientStart: Color(0xFFEAE8FF),
      cardGradientEnd:   Color(0xFFF5F4FF),
    );
  }

  @override
  AppColorsExtension copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? textPrimary,
    Color? textSecondary,
    Color? textDisabled,
    Color? primaryAction,
    Color? actionDisabled,
    Color? border,
    Color? income,
    Color? expense,
    Color? warning,
    Color? error,
    Color? accentGlow,
    Color? cardGradientStart,
    Color? cardGradientEnd,
  }) {
    return AppColorsExtension(
      background:        background        ?? this.background,
      surface:           surface           ?? this.surface,
      surfaceElevated:   surfaceElevated   ?? this.surfaceElevated,
      textPrimary:       textPrimary       ?? this.textPrimary,
      textSecondary:     textSecondary     ?? this.textSecondary,
      textDisabled:      textDisabled      ?? this.textDisabled,
      primaryAction:     primaryAction     ?? this.primaryAction,
      actionDisabled:    actionDisabled    ?? this.actionDisabled,
      border:            border            ?? this.border,
      income:            income            ?? this.income,
      expense:           expense           ?? this.expense,
      warning:           warning           ?? this.warning,
      error:             error             ?? this.error,
      accentGlow:        accentGlow        ?? this.accentGlow,
      cardGradientStart: cardGradientStart ?? this.cardGradientStart,
      cardGradientEnd:   cardGradientEnd   ?? this.cardGradientEnd,
    );
  }

  @override
  AppColorsExtension lerp(ThemeExtension<AppColorsExtension>? other, double t) {
    if (other is! AppColorsExtension) return this;
    return AppColorsExtension(
      background:        Color.lerp(background,        other.background,        t)!,
      surface:           Color.lerp(surface,           other.surface,           t)!,
      surfaceElevated:   Color.lerp(surfaceElevated,   other.surfaceElevated,   t)!,
      textPrimary:       Color.lerp(textPrimary,       other.textPrimary,       t)!,
      textSecondary:     Color.lerp(textSecondary,     other.textSecondary,     t)!,
      textDisabled:      Color.lerp(textDisabled,      other.textDisabled,      t)!,
      primaryAction:     Color.lerp(primaryAction,     other.primaryAction,     t)!,
      actionDisabled:    Color.lerp(actionDisabled,    other.actionDisabled,    t)!,
      border:            Color.lerp(border,            other.border,            t)!,
      income:            Color.lerp(income,            other.income,            t)!,
      expense:           Color.lerp(expense,           other.expense,           t)!,
      warning:           Color.lerp(warning,           other.warning,           t)!,
      error:             Color.lerp(error,             other.error,             t)!,
      accentGlow:        Color.lerp(accentGlow,        other.accentGlow,        t)!,
      cardGradientStart: Color.lerp(cardGradientStart, other.cardGradientStart, t)!,
      cardGradientEnd:   Color.lerp(cardGradientEnd,   other.cardGradientEnd,   t)!,
    );
  }
}

extension AppColorsBuildContextExt on BuildContext {
  AppColorsExtension get appColors =>
      Theme.of(this).extension<AppColorsExtension>() ??
      AppColorsExtension.dark();
}
