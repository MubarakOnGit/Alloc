import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/export_data_service.dart';
import '../../../core/services/sync_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/balance_providers.dart';
import '../../providers/category_providers.dart';
import '../../providers/dashboard_providers.dart';
import '../../providers/database_provider.dart';
import '../../providers/goal_providers.dart';
import '../../providers/onboarding_providers.dart';
import '../../providers/settings_providers.dart';
import '../../providers/sync_provider.dart';
import '../../providers/transaction_providers.dart';
import '../auth/cloud_sync_screen.dart';
import '../categories/categories_detailed_screen.dart';
import '../onboarding/onboarding_intro_screen.dart';
import 'about_screen.dart';
import 'currency_settings_screen.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  final ValueChanged<int>? onNavigateTo;
  final bool isEmbeddedInShell;

  const ProfileScreen({
    super.key,
    this.onNavigateTo,
    this.isEmbeddedInShell = false,
  });

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const ProfileScreen());

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

typedef SettingsScreen = ProfileScreen;

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  static const Color ink = Color(0xFF151713);
  static const Color canvas = Color(0xFFF6F7F3);
  static const Color lime = Color(0xFFB9F36B);
  static const Color muted = Color(0xFF858A80);
  static const Color border = Color(0xFFECEEE8);

  bool _isSyncing = false;

  String _formatLastBackup(DateTime? dt) {
    if (dt == null) return 'Never';
    final now = DateTime.now();
    final timeStr = DateFormat('h:mm a').format(dt);
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return 'Today, $timeStr';
    }
    return DateFormat('dd MMM, h:mm a').format(dt);
  }

  Future<void> _handleSync() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      Navigator.of(context).push(CloudSyncScreen.route());
      return;
    }

    setState(() => _isSyncing = true);
    try {
      await ref.read(syncNotifierProvider.notifier).syncNow();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cloud sync completed successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sync failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final syncState = ref.watch(syncNotifierProvider);

    final String displayName;
    final String email;
    final String initials;
    final String accountType;

    if (user != null) {
      final rawName = (user.userMetadata?['full_name'] as String?)?.trim();
      email = user.email ?? 'mubarak@example.com';
      displayName = (rawName != null && rawName.isNotEmpty)
          ? rawName
          : (email.split('@').first.replaceAll('.', ' '));

      final parts = displayName.split(' ');
      if (parts.length >= 2) {
        initials = '${parts[0][0]}${parts[1][0]}'.toUpperCase();
      } else if (displayName.isNotEmpty) {
        initials = displayName.substring(0, displayName.length >= 2 ? 2 : 1).toUpperCase();
      } else {
        initials = 'AL';
      }
      accountType = 'Personal account';
    } else {
      displayName = 'Personal Account';
      email = 'Local storage only';
      initials = 'AL';
      accountType = 'Offline account';
    }

    final isSynced = user != null && syncState.status != SyncStatus.error;
    final lastBackupStr = _formatLastBackup(syncState.lastSyncedAt);

    return Scaffold(
      backgroundColor: canvas,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _header(),
                    const SizedBox(height: 29),
                    _intro(),
                    const SizedBox(height: 20),
                    _profileCard(displayName, email, initials, accountType),
                    const SizedBox(height: 25),
                    _sectionTitle('Your data'),
                    const SizedBox(height: 13),
                    _syncCard(isSynced, lastBackupStr),
                    const SizedBox(height: 13),
                    _storageCard(),
                    const SizedBox(height: 25),
                    _sectionTitle('Devices'),
                    const SizedBox(height: 13),
                    _devicesCard(user != null),
                    const SizedBox(height: 25),
                    _sectionTitle('Account'),
                    const SizedBox(height: 13),
                    _menuCard([
                      _MenuData(
                        icon: Icons.person_outline_rounded,
                        title: 'Personal information',
                        subtitle: user != null ? 'Manage account & cloud backup' : 'Sign in to sync across devices',
                        onTap: () => Navigator.of(context).push(CloudSyncScreen.route()),
                      ),
                      _MenuData(
                        icon: Icons.category_outlined,
                        title: 'Categories & Allocations',
                        subtitle: 'Manage buckets and budget rules',
                        onTap: () => Navigator.of(context).push(CategoriesDetailedScreen.route()),
                      ),
                      _MenuData(
                        icon: Icons.attach_money_rounded,
                        title: 'Display currency',
                        subtitle: 'Set preferred currency symbol',
                        onTap: () => Navigator.of(context).push(CurrencySettingsScreen.route()),
                      ),
                      _MenuData(
                        icon: Icons.brightness_6_outlined,
                        title: 'Appearance',
                        subtitle: 'Light, Dark, or System theme',
                        onTap: () => _showThemeSelectionSheet(context),
                      ),
                      _MenuData(
                        icon: Icons.file_download_outlined,
                        title: 'Export data',
                        subtitle: 'Export transactions to CSV',
                        onTap: () => _exportCsv(context),
                      ),
                    ]),
                    const SizedBox(height: 25),
                    _sectionTitle('Support'),
                    const SizedBox(height: 13),
                    _menuCard([
                      _MenuData(
                        icon: Icons.help_outline_rounded,
                        title: 'Help & support',
                        subtitle: 'Get help using Alloc',
                        onTap: () => _showHelpDialog(context),
                      ),
                      _MenuData(
                        icon: Icons.info_outline_rounded,
                        title: 'About Alloc',
                        subtitle: 'Version 1.0.0',
                        onTap: () => Navigator.of(context).push(AboutScreen.route()),
                      ),
                    ]),
                    const SizedBox(height: 20),
                    _signOutButton(context, user != null),
                    const SizedBox(height: 14),
                    const Center(
                      child: Text(
                        'ALLOC • GIVE EVERY RUPEE A PURPOSE',
                        style: TextStyle(
                          color: muted,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!widget.isEmbeddedInShell) _bottomNav(),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: ink,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.grid_view_rounded, color: lime, size: 21),
        ),
        const SizedBox(width: 10),
        const Text(
          'alloc',
          style: TextStyle(
            color: ink,
            fontSize: 23,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.2,
          ),
        ),
        const Spacer(),
        _iconButton(
          Icons.settings_outlined,
          onTap: () => Navigator.of(context).push(CloudSyncScreen.route()),
        ),
      ],
    );
  }

  Widget _intro() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Your profile',
          style: TextStyle(
            color: ink,
            fontSize: 31,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.2,
          ),
        ),
        SizedBox(height: 7),
        Text(
          'Your account, devices and data in one place.',
          style: TextStyle(color: muted, fontSize: 13),
        ),
      ],
    );
  }

  Widget _profileCard(String name, String email, String initials, String badge) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(CloudSyncScreen.route()),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Container(
              width: 57,
              height: 57,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF4DE),
                borderRadius: BorderRadius.circular(19),
              ),
              child: Center(
                child: Text(
                  initials,
                  style: const TextStyle(
                    color: ink,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    email,
                    style: const TextStyle(color: muted, fontSize: 11),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 7),
                  Text(
                    badge,
                    style: const TextStyle(
                      color: Color(0xFF658A47),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: muted),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: ink,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
      ),
    );
  }

  Widget _syncCard(bool isSynced, String lastBackupStr) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: ink,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: lime.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.cloud_done_outlined,
                  color: lime,
                  size: 21,
                ),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cloud sync',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Your data is backed up',
                      style: TextStyle(color: Colors.white60, fontSize: 10),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: lime.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isSynced ? 'Synced' : 'Local',
                  style: const TextStyle(
                    color: lime,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(height: 1, color: Colors.white12),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Last backup',
                style: TextStyle(color: Colors.white60, fontSize: 11),
              ),
              Text(
                lastBackupStr,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            height: 45,
            child: OutlinedButton.icon(
              onPressed: _isSyncing ? null : _handleSync,
              icon: _isSyncing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.sync_rounded, size: 17),
              label: Text(
                _isSyncing ? 'Syncing...' : 'Sync now',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white30),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _storageCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: border),
      ),
      child: const Row(
        children: [
          _CircleIcon(icon: Icons.phone_android_rounded),
          SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Local storage',
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Your data stays available offline',
                  style: TextStyle(color: muted, fontSize: 10),
                ),
              ],
            ),
          ),
          Text(
            'Available',
            style: TextStyle(
              color: Color(0xFF658A47),
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _devicesCard(bool isLoggedIn) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          _deviceRow(
            icon: Icons.phone_iphone_rounded,
            name: 'iPhone',
            detail: 'This device • Last active now',
            current: true,
          ),
          if (isLoggedIn) ...[
            const SizedBox(height: 15),
            const Divider(height: 1, color: border),
            const SizedBox(height: 15),
            _deviceRow(
              icon: Icons.laptop_mac_rounded,
              name: 'MacBook Pro',
              detail: 'Cloud session • Active recently',
              current: false,
            ),
          ],
        ],
      ),
    );
  }

  Widget _deviceRow({
    required IconData icon,
    required String name,
    required String detail,
    required bool current,
  }) {
    return Row(
      children: [
        Container(
          width: 39,
          height: 39,
          decoration: BoxDecoration(
            color: const Color(0xFFF0F2EC),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: ink, size: 20),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (current) ...[
                    const SizedBox(width: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF4DE),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'This device',
                        style: TextStyle(
                          color: Color(0xFF547A36),
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                detail,
                style: const TextStyle(color: muted, fontSize: 10),
              ),
            ],
          ),
        ),
        const Icon(Icons.more_horiz_rounded, color: muted),
      ],
    );
  }

  Widget _menuCard(List<_MenuData> items) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Column(
        children: List.generate(items.length, (index) {
          final item = items[index];
          return Column(
            children: [
              InkWell(
                onTap: item.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  child: Row(
                    children: [
                      Icon(item.icon, color: ink, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: const TextStyle(
                                color: ink,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.subtitle,
                              style: const TextStyle(color: muted, fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: muted,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              if (index != items.length - 1)
                const Divider(height: 1, color: border),
            ],
          );
        }),
      ),
    );
  }

  Widget _signOutButton(BuildContext context, bool isLoggedIn) {
    return SizedBox(
      width: double.infinity,
      height: 51,
      child: OutlinedButton.icon(
        onPressed: () {
          if (isLoggedIn) {
            _confirmSignOut(context);
          } else {
            _confirmWipeData(context);
          }
        },
        icon: Icon(
          isLoggedIn ? Icons.logout_rounded : Icons.delete_outline_rounded,
          size: 18,
        ),
        label: Text(
          isLoggedIn ? 'Sign out' : 'Wipe all local data',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFB35B50),
          side: const BorderSide(color: Color(0xFFE8D5D1)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
    );
  }

  void _confirmSignOut(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Sign out?', style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
          content: const Text(
            'Your local data will remain safe on this device. You can sign back in at any time to resume cloud sync.',
            style: TextStyle(color: muted, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: muted, fontWeight: FontWeight.w700)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFB35B50),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                await ref.read(authControllerProvider.notifier).signOut();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Signed out successfully')),
                  );
                }
              },
              child: const Text('Sign out', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  void _confirmWipeData(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Wipe All Data?', style: TextStyle(color: Color(0xFFB35B50), fontWeight: FontWeight.w800)),
          content: const Text(
            'This will permanently delete all your transactions, categories, and settings. This action cannot be undone.',
            style: TextStyle(color: muted, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: muted, fontWeight: FontWeight.w700)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFB35B50),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () async {
                Navigator.pop(ctx);

                final db = ref.read(databaseProvider);
                await db.wipeAllData();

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

                if (context.mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const OnboardingIntroScreen()),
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

  void _showThemeSelectionSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Appearance', style: TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.brightness_auto_rounded, color: ink),
                  title: const Text('System Theme', style: TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () {
                    ref.read(themeModeProvider.notifier).setThemeMode(ThemeMode.system);
                    Navigator.pop(ctx);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.light_mode_rounded, color: ink),
                  title: const Text('Light', style: TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () {
                    ref.read(themeModeProvider.notifier).setThemeMode(ThemeMode.light);
                    Navigator.pop(ctx);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.dark_mode_rounded, color: ink),
                  title: const Text('Dark', style: TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () {
                    ref.read(themeModeProvider.notifier).setThemeMode(ThemeMode.dark);
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _exportCsv(BuildContext context) async {
    try {
      final service = ref.read(exportDataServiceProvider);
      await service.exportTransactionsToCsv();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Alloc Support', style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
        content: const Text(
          'Alloc uses double-entry financial accounting to ensure your money is strictly balanced across your buckets and goals.\n\nFor questions, bug reports, or feedback, visit our documentation or contact support.',
          style: TextStyle(color: muted, fontSize: 13, height: 1.4),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ink,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _iconButton(IconData icon, {VoidCallback? onTap}) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: border),
          ),
          child: Icon(icon, color: ink, size: 19),
        ),
      ),
    );
  }

  Widget _bottomNav() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _navItem(Icons.home_rounded, 'Home', 0),
          _navItem(Icons.receipt_long_rounded, 'Activity', 1),
          _navItem(Icons.pie_chart_rounded, 'Buckets', 2),
          _navItem(Icons.flag_rounded, 'Goals', 3),
          _navItem(Icons.person_rounded, 'Profile', 4, active: true),
        ],
      ),
    );
  }

  Widget _navItem(IconData icon, String label, int index, {bool active = false}) {
    return GestureDetector(
      onTap: widget.onNavigateTo != null ? () => widget.onNavigateTo!(index) : null,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 21, color: active ? ink : muted),
          const SizedBox(height: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: active ? FontWeight.w800 : FontWeight.w500,
              color: active ? ink : muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuData {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuData({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
}

class _CircleIcon extends StatelessWidget {
  final IconData icon;

  const _CircleIcon({required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: const Color(0xFFF0F2EC),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, color: _ProfileScreenState.ink, size: 20),
    );
  }
}
