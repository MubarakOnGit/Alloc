import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../categories/categories_detailed_screen.dart';
import 'currency_settings_screen.dart';
import 'about_screen.dart';
import '../../../core/services/export_data_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/settings_providers.dart';
import '../../providers/database_provider.dart';
import '../../providers/onboarding_providers.dart';
import '../../providers/dashboard_providers.dart';
import '../../providers/transaction_providers.dart';
import '../../providers/goal_providers.dart';
import '../../providers/balance_providers.dart';
import '../../providers/category_providers.dart';
import '../onboarding/onboarding_intro_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const SettingsScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F11),
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-0.2, -0.6),
            radius: 1.3,
            colors: isDark
                ? const [Color(0xFF1E40AF), Color(0xFF0F0F11)]
                : [context.appColors.primaryAction.withValues(alpha: 0.1), const Color(0xFF0F0F11)],
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildAppBar(context),
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  children: [
                    _SettingsTile(
                      icon: Icons.category_outlined,
                      label: 'Categories & Allocations',
                      subtitle: 'Manage categories and budget allocations',
                      isDark: isDark,
                      onTap: () => Navigator.of(context).push(CategoriesDetailedScreen.route()),
                    ),
                    _SettingsTile(
                      icon: Icons.attach_money_rounded,
                      label: 'Currency',
                      subtitle: 'Change the display currency',
                      isDark: isDark,
                      onTap: () => Navigator.of(context).push(CurrencySettingsScreen.route()),
                    ),
                    _SettingsTile(
                      icon: Icons.brightness_6_outlined,
                      label: 'Appearance',
                      subtitle: 'Light, Dark, or System theme',
                      isDark: isDark,
                      onTap: () => _showThemeSelectionSheet(context, ref, isDark),
                    ),
                    _SettingsTile(
                      icon: Icons.file_download_outlined,
                      label: 'Export Data',
                      subtitle: 'Export transactions to CSV',
                      isDark: isDark,
                      onTap: () async {
                        try {
                          final service = ref.read(exportDataServiceProvider);
                          await service.exportTransactionsToCsv();
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                          }
                        }
                      },
                    ),
                    _SettingsTile(
                      icon: Icons.info_outline_rounded,
                      label: 'About',
                      subtitle: 'App version and info',
                      isDark: isDark,
                      onTap: () => Navigator.of(context).push(AboutScreen.route()),
                    ),
                    const SizedBox(height: 32),
                    _DangerTile(
                      icon: Icons.delete_forever_rounded,
                      label: 'Wipe All Data',
                      subtitle: 'Permanently delete all transactions and settings',
                      isDark: isDark,
                      onTap: () => _confirmWipeData(context, ref, isDark),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFF1C1C1E),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
              ),
              child: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 16),
            ),
          ),
          const SizedBox(width: 16),
          const Text(
            'Settings',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  void _showThemeSelectionSheet(BuildContext context, WidgetRef ref, bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF151E2E) : context.appColors.surfaceElevated,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Appearance', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 16),
                  _ThemeOptionTile(
                    label: 'System Theme',
                    mode: ThemeMode.system,
                    ref: ref,
                    isDark: isDark,
                  ),
                  _ThemeOptionTile(
                    label: 'Light',
                    mode: ThemeMode.light,
                    ref: ref,
                    isDark: isDark,
                  ),
                  _ThemeOptionTile(
                    label: 'Dark',
                    mode: ThemeMode.dark,
                    ref: ref,
                    isDark: isDark,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _confirmWipeData(BuildContext context, WidgetRef ref, bool isDark) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF1C1C1E) : context.appColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Colors.white.withValues(alpha: 0.05))),
          title: const Text('Wipe All Data?', style: TextStyle(color: Color(0xFFFB7185), fontWeight: FontWeight.w700)),
          content: const Text(
            'This will permanently delete all your transactions, categories, and settings. This action cannot be undone.',
            style: TextStyle(color: Colors.white70, fontSize: 15),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFB7185),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () async {
                Navigator.of(dialogContext).pop();

                // 1. Wipe all database rows
                final db = ref.read(databaseProvider);
                await db.wipeAllData();

                // 2. Invalidate every data-holding provider so
                //    nothing stale is shown if the user re-enters the app.
                ref.invalidate(isOnboardingCompleteProvider);
                ref.invalidate(dashboardStateProvider);
                ref.invalidate(transactionHistoryProvider);
                ref.invalidate(goalsProgressProvider);
                ref.invalidate(unallocatedGoalsBalanceProvider);
                ref.invalidate(primaryCurrencyProvider);
                ref.invalidate(allCategoriesWithAccountsProvider);
                ref.invalidate(spendableCategoriesProvider);
                ref.invalidate(categoryTreeProvider);
                ref.invalidate(transferableAccountsProvider);
                ref.invalidate(totalInternalBalanceProvider);
                ref.invalidate(totalIncomeProvider);
                ref.invalidate(totalExpensesProvider);

                // 3. Navigate to onboarding and remove every route from the stack
                if (context.mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(
                        builder: (_) => const OnboardingIntroScreen()),
                    (route) => false,
                  );
                }
              },
              child: const Text('Wipe Data', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }
}

class _ThemeOptionTile extends StatelessWidget {
  final String label;
  final ThemeMode mode;
  final WidgetRef ref;
  final bool isDark;

  const _ThemeOptionTile({
    required this.label,
    required this.mode,
    required this.ref,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final currentMode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    final isSelected = currentMode == mode;

    return InkWell(
      onTap: () {
        ref.read(themeModeProvider.notifier).setThemeMode(mode);
        Navigator.of(context).pop();
      },
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500)),
            if (isSelected)
              const Icon(Icons.check, color: Color(0xFF34D399)),
          ],
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final bool isDark;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF151E2E) : context.appColors.surfaceElevated,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : context.appColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E40AF).withValues(alpha: 0.2) : context.appColors.primaryAction.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 22, color: isDark ? const Color(0xFF60A5FA) : context.appColors.primaryAction),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white54, size: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _DangerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final bool isDark;
  final VoidCallback onTap;

  const _DangerTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFFFB7185).withValues(alpha: 0.1) : context.appColors.expense.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: isDark ? const Color(0xFFFB7185).withValues(alpha: 0.2) : context.appColors.expense.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFFFB7185).withValues(alpha: 0.2) : context.appColors.expense.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 22, color: const Color(0xFFFB7185)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(color: Color(0xFFFB7185), fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(subtitle, style: TextStyle(color: const Color(0xFFFB7185).withValues(alpha: 0.7), fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
