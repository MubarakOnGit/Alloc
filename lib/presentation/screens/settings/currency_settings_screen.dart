import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../providers/settings_providers.dart';
import '../../providers/service_providers.dart';

// Common currency options
const _kCurrencies = [
  ('AED', 'UAE Dirham'),
  ('USD', 'US Dollar'),
  ('EUR', 'Euro'),
  ('GBP', 'British Pound'),
  ('SAR', 'Saudi Riyal'),
  ('QAR', 'Qatari Riyal'),
  ('KWD', 'Kuwaiti Dinar'),
  ('INR', 'Indian Rupee'),
];

class CurrencySettingsScreen extends ConsumerStatefulWidget {
  const CurrencySettingsScreen({Key? key}) : super(key: key);

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const CurrencySettingsScreen());

  @override
  ConsumerState<CurrencySettingsScreen> createState() =>
      _CurrencySettingsScreenState();
}

class _CurrencySettingsScreenState
    extends ConsumerState<CurrencySettingsScreen> {
  bool _isSaving = false;

  @override
  Widget build(BuildContext context) {
    final currencyAsync = ref.watch(primaryCurrencyProvider);

    return Scaffold(
      backgroundColor: context.appColors.background,
      appBar: AppBar(
        backgroundColor: context.appColors.background,
        elevation: 0,
        title: Text('Currency', style: AppTypography.title),
        centerTitle: false,
      ),
      body: currencyAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            Center(child: Text('Error: $e', style: AppTypography.body)),
        data: (currentCurrency) => Column(
          children: [
            Container(
              margin: const EdgeInsets.all(AppSpacing.p24),
              padding: const EdgeInsets.all(AppSpacing.p16),
              decoration: BoxDecoration(
                color: context.appColors.surfaceElevated,
                borderRadius:
                    BorderRadius.circular(AppSpacing.radiusMedium),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      size: 18, color: context.appColors.textSecondary),
                  const SizedBox(width: AppSpacing.p12),
                  Expanded(
                    child: Text(
                      'Changing currency only affects how amounts are displayed. '
                      'All ledger values remain unchanged in their original minor units.',
                      style: AppTypography.caption
                          .copyWith(color: context.appColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.p24),
                itemCount: _kCurrencies.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, color: context.appColors.border),
                itemBuilder: (context, i) {
                  final (code, name) = _kCurrencies[i];
                  final isSelected = code == currentCurrency;

                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(code, style: AppTypography.bodyStrong),
                    subtitle: Text(name,
                        style: AppTypography.caption
                            .copyWith(color: context.appColors.textSecondary)),
                    trailing: isSelected
                        ? Icon(Icons.check_rounded,
                            color: context.appColors.income, size: 20)
                        : null,
                    onTap: _isSaving
                        ? null
                        : () => _changeCurrency(code, currentCurrency),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changeCurrency(
      String newCode, String currentCode) async {
    if (newCode == currentCode) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Change Currency', style: AppTypography.title),
        content: Text(
          'Display currency will change from $currentCode to $newCode.\n\n'
          'All existing amounts remain unchanged — this is a display-only setting.',
          style: AppTypography.body,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isSaving = true);
    try {
      await ref
          .read(configurationServiceProvider)
          .updateCurrency(newCode);
      ref.invalidate(primaryCurrencyProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

