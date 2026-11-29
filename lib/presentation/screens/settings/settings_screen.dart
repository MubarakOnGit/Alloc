import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/export_data_service.dart';
import '../../../core/services/sync_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/account_providers.dart';
import '../../providers/balance_providers.dart';
import '../../providers/category_providers.dart';
import '../../providers/dashboard_providers.dart';
import '../../providers/goal_providers.dart';
import '../../providers/onboarding_providers.dart';
import '../../providers/settings_providers.dart';
import '../../providers/sync_provider.dart';
import '../../providers/transaction_providers.dart';
import '../auth/cloud_sync_screen.dart';
import '../categories/categories_detailed_screen.dart';
import '../goals/goals_screen.dart';
import '../main_shell.dart';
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
  static const Color dangerRed = Color(0xFFB35B50);
  static const Color dangerBg = Color(0xFFFFF2EF);
  static const Color dangerBorder = Color(0xFFF2DDD7);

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
      final res = await ref.read(syncNotifierProvider.notifier).syncNow();
      if (mounted) {
        if (res.success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cloud sync completed successfully')),
          );
        } else if (res.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(res.errorMessage!)),
          );
        }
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

  void _navigateToTab(int index) {
    if (widget.onNavigateTo != null) {
      widget.onNavigateTo!(index);
    } else {
      final shell = MainShell.of(context);
      if (shell != null) {
        shell.setTab(index);
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => MainShell(initialIndex: index)),
          (route) => false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final syncState = ref.watch(syncNotifierProvider);
    final primaryCurrencyAsync = ref.watch(primaryCurrencyProvider);
    final themeModeAsync = ref.watch(themeModeProvider);

    final currencyCode = primaryCurrencyAsync.value ?? 'INR';
    final currencyDisplay = currencyCode == 'INR'
        ? 'INR ₹'
        : currencyCode == 'USD'
            ? 'USD \$'
            : currencyCode == 'EUR'
                ? 'EUR €'
                : currencyCode == 'GBP'
                    ? 'GBP £'
                    : currencyCode;

    final themeName = themeModeAsync.value == ThemeMode.dark
        ? 'Dark'
        : themeModeAsync.value == ThemeMode.light
            ? 'Light'
            : 'System';

    final String displayName;
    final String email;
    final String initials;
    final String accountType;

    if (user != null) {
      final rawName = (user.userMetadata?['full_name'] as String?)?.trim();
      email = user.email ?? 'user@alloc.app';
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
                    _header(user != null),
                    const SizedBox(height: 29),
                    _intro(),
                    const SizedBox(height: 20),
                    _profileCard(displayName, email, initials, accountType),
                    const SizedBox(height: 25),
                    _sectionTitle('Account & Data'),
                    const SizedBox(height: 13),
                    _syncCard(user != null, isSynced, lastBackupStr),
                    const SizedBox(height: 13),
                    _storageCard(),
                    const SizedBox(height: 25),
                    _sectionTitle('Devices'),
                    const SizedBox(height: 13),
                    _devicesCard(user != null),
                    const SizedBox(height: 25),
                    _sectionTitle('Preferences'),
                    const SizedBox(height: 12),
                    _settingsGroup([
                      _SettingData(
                        icon: Icons.currency_exchange_rounded,
                        title: 'Display currency',
                        subtitle: 'Set preferred currency symbol',
                        trailing: currencyDisplay,
                        onTap: () => Navigator.of(context).push(CurrencySettingsScreen.route()),
                      ),
                      _SettingData(
                        icon: Icons.palette_outlined,
                        title: 'Appearance',
                        subtitle: 'Light, Dark, or System theme',
                        trailing: themeName,
                        onTap: () => _showThemeSelectionSheet(context),
                      ),
                    ]),
                    const SizedBox(height: 25),
                    _sectionTitle('Budget structure'),
                    const SizedBox(height: 12),
                    _settingsGroup([
                      _SettingData(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'Categories & Allocations',
                        subtitle: 'Manage buckets and budget rules',
                        onTap: () => _navigateToTab(2),
                      ),
                      _SettingData(
                        icon: Icons.pie_chart_outline_rounded,
                        title: 'Allocation percentages',
                        subtitle: 'Configure how income is divided',
                        trailing: '100%',
                        onTap: () => _navigateToTab(2),
                      ),
                      _SettingData(
                        icon: Icons.flag_outlined,
                        title: 'Goal allocation',
                        subtitle: 'Manage goal funding preferences',
                        onTap: () => _navigateToTab(3),
                      ),
                    ]),
                    const SizedBox(height: 25),
                    _sectionTitle('Data & export'),
                    const SizedBox(height: 12),
                    _settingsGroup([
                      _SettingData(
                        icon: Icons.file_download_outlined,
                        title: 'Export data',
                        subtitle: 'Download transactions as CSV',
                        onTap: () => _exportCsv(context),
                      ),
                    ]),
                    const SizedBox(height: 25),
                    _sectionTitle('Support & info'),
                    const SizedBox(height: 12),
                    _settingsGroup([
                      _SettingData(
                        icon: Icons.help_outline_rounded,
                        title: 'Help & support',
                        subtitle: 'Get help using Alloc',
                        onTap: () => _showHelpDialog(context),
                      ),
                      _SettingData(
                        icon: Icons.info_outline_rounded,
                        title: 'About Alloc',
                        subtitle: 'Version, terms and acknowledgements',
                        trailing: '1.0.0',
                        onTap: () => Navigator.of(context).push(AboutScreen.route()),
                      ),
                    ]),
                    const SizedBox(height: 25),
                    _dangerCard(user != null),
                    const SizedBox(height: 20),
                    _accountActionButton(context, user != null),
                    const SizedBox(height: 22),
                    const Center(
                      child: Column(
                        children: [
                          Text(
                            'alloc',
                            style: TextStyle(
                              color: ink,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1,
                            ),
                          ),
                          SizedBox(height: 5),
                          Text(
                            'GIVE EVERY RUPEE A PURPOSE',
                            style: TextStyle(
                              color: muted,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.3,
                            ),
                          ),
                        ],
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

  Widget _header(bool isLoggedIn) {
    return Row(
      children: [
        const Text(
          'alloc',
          style: TextStyle(
            color: ink,
            fontSize: 29,
            fontWeight: FontWeight.w900,
            letterSpacing: -1.7,
          ),
        ),
        const Text(
          '.',
          style: TextStyle(
            color: Color(0xFF79B93B),
            fontSize: 29,
            fontWeight: FontWeight.w900,
          ),
        ),
        const Spacer(),
        _iconButton(
          isLoggedIn ? Icons.logout_rounded : Icons.login_rounded,
          tooltip: isLoggedIn ? 'Sign out' : 'Log in',
          onTap: () {
            if (isLoggedIn) {
              _confirmSignOut(context);
            } else {
              Navigator.of(context).push(CloudSyncScreen.route());
            }
          },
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
          'Your account, preferences and data in one place.',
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

  Widget _syncCard(bool isLoggedIn, bool isSynced, String lastBackupStr) {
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
                  color: lime.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  isLoggedIn ? Icons.cloud_done_outlined : Icons.cloud_outlined,
                  color: lime,
                  size: 21,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isLoggedIn ? 'Cloud backup' : 'Cloud account',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isLoggedIn
                          ? 'Your data is backed up to your account'
                          : 'Sign in to access your data across devices',
                      style: const TextStyle(color: Colors.white60, fontSize: 10),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: lime.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isLoggedIn ? (isSynced ? 'Backed up' : 'Syncing') : 'Offline',
                  style: const TextStyle(
                    color: lime,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (isLoggedIn) ...[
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
          ],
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
                  : Icon(
                      isLoggedIn ? Icons.sync_rounded : Icons.login_rounded,
                      size: 17,
                    ),
              label: Text(
                _isSyncing
                    ? 'Syncing...'
                    : (isLoggedIn ? 'Sync now' : 'Log in to account'),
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

  Widget _settingsGroup(List<_SettingData> items) {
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
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F3EE),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(item.icon, color: ink, size: 19),
                      ),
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
                              style: const TextStyle(
                                color: muted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (item.trailing != null) ...[
                        Text(
                          item.trailing!,
                          style: const TextStyle(
                            color: muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: muted,
                        size: 19,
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

  Widget _dangerCard(bool isLoggedIn) {
    return InkWell(
      onTap: () => _confirmWipeData(context, isLoggedIn),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: dangerBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: dangerBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 39,
              height: 39,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.delete_outline_rounded,
                color: dangerRed,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Wipe data',
                    style: TextStyle(
                      color: Color(0xFFAD5148),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isLoggedIn
                        ? 'Permanently delete local & cloud data'
                        : 'Remove local app data and start fresh',
                    style: const TextStyle(
                      color: Color(0xFF9A7771),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: dangerRed,
            ),
          ],
        ),
      ),
    );
  }

  Widget _accountActionButton(BuildContext context, bool isLoggedIn) {
    if (isLoggedIn) {
      return SizedBox(
        width: double.infinity,
        height: 51,
        child: OutlinedButton.icon(
          onPressed: () => _confirmSignOut(context),
          icon: const Icon(Icons.logout_rounded, size: 18),
          label: const Text(
            'Sign out',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: dangerRed,
            side: const BorderSide(color: Color(0xFFE8D5D1)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
        ),
      );
    } else {
      return SizedBox(
        width: double.infinity,
        height: 51,
        child: ElevatedButton.icon(
          onPressed: () => Navigator.of(context).push(CloudSyncScreen.route()),
          icon: const Icon(Icons.login_rounded, size: 18),
          label: const Text(
            'Sign in to cloud backup',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: ink,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
        ),
      );
    }
  }

  void _confirmSignOut(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F3EE),
                    shape: BoxShape.circle,
                    border: Border.all(color: border),
                  ),
                  child: const Icon(
                    Icons.logout_rounded,
                    color: ink,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Sign out of Alloc?',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: ink,
                    fontSize: 20,
                    letterSpacing: -0.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Your local data will remain safe on this device. You can sign back in anytime to resume cloud sync.',
                  style: TextStyle(
                    color: muted,
                    fontSize: 13,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: ink,
                            side: const BorderSide(color: border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: dangerRed,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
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
                          child: const Text(
                            'Sign out',
                            style: TextStyle(fontWeight: FontWeight.w800),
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
      },
    );
  }

  void _confirmWipeData(BuildContext context, bool isLoggedIn) {
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: dangerBg,
                    shape: BoxShape.circle,
                    border: Border.all(color: dangerBorder),
                  ),
                  child: const Icon(
                    Icons.delete_forever_rounded,
                    color: dangerRed,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  isLoggedIn ? 'Wipe All Data?' : 'Reset All Local Data?',
                  style: const TextStyle(
                    color: ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  isLoggedIn
                      ? 'This will permanently delete all your financial records, categories, and settings from both this device and your Supabase cloud account. This action cannot be undone.'
                      : 'This will permanently delete all your transactions, categories, and settings from this device. This action cannot be undone.',
                  style: const TextStyle(
                    color: muted,
                    fontSize: 13,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: ink,
                            side: const BorderSide(color: border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: dangerRed,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () async {
                            Navigator.pop(ctx);

                            if (isLoggedIn) {
                              try {
                                await ref.read(syncServiceProvider).wipeCloudData();
                              } catch (e) {
                                debugPrint('Failed to wipe cloud data: $e');
                              }
                            }

                            final onboardingService = ref.read(onboardingServiceProvider);
                            await onboardingService.resetToDefaults();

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
                            ref.invalidate(allocationBreakdownProvider);
                            ref.invalidate(categorySpendingMapProvider);
                            ref.invalidate(categoryAllocationsProvider(null));
                            ref.invalidate(categoryIconsMapProvider);
                            ref.invalidate(incomeSourcesProvider);
                            ref.invalidate(expenseReasonsProvider);
                            ref.invalidate(expenseDestinationsProvider);
                            ref.invalidate(externalAccountsProvider);

                            if (context.mounted) {
                              Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(builder: (_) => const OnboardingIntroScreen()),
                                (route) => false,
                              );
                            }
                          },
                          child: const Text(
                            'Wipe Data',
                            style: TextStyle(fontWeight: FontWeight.w800),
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
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F3EE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.help_outline_rounded, color: ink, size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Alloc Support',
                    style: TextStyle(fontWeight: FontWeight.w800, color: ink, fontSize: 18),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Alloc uses double-entry financial accounting to ensure your money is strictly balanced across your buckets and goals.\n\nFor questions, bug reports, or feedback, visit our documentation or contact support.',
                style: TextStyle(color: muted, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ink,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _iconButton(IconData icon, {String? tooltip, VoidCallback? onTap}) {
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
      onTap: () => _navigateToTab(index),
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

class _SettingData {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? trailing;
  final VoidCallback onTap;

  const _SettingData({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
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
