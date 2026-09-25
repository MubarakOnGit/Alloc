import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/domain/transaction.dart';
import '../../core/services/transaction_service.dart';
import '../../core/theme/app_colors.dart';
import 'app_balance_display.dart';

class AppTransactionTile extends StatelessWidget {
  final TransactionHistoryEntry entry;
  final VoidCallback? onTap;

  const AppTransactionTile({
    Key? key,
    required this.entry,
    this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM d  \u2022  HH:mm');
    final isIncome = entry.type == TransactionType.income;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF151E2E) : context.appColors.surfaceElevated,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.06) : context.appColors.border, width: 1),
        ),
        child: Row(
          children: [
            Container(
              width: 46, height: 46,
              decoration: BoxDecoration(
                gradient: isIncome
                    ? const LinearGradient(colors: [Color(0xFF86EFAC), Color(0xFF4ADE80)])
                    : const LinearGradient(colors: [Color(0xFFF9A8D4), Color(0xFFF472B6)]),
                shape: BoxShape.circle,
              ),
              child: Icon(isIncome ? Icons.arrow_downward_rounded : Icons.shopping_bag_outlined, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.title ?? 'Transaction', style: TextStyle(color: isDark ? Colors.white : context.appColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.1), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Text(dateFormat.format(entry.date), style: TextStyle(color: isDark ? Colors.white.withValues(alpha: 0.4) : context.appColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            AppBalanceDisplay(
              minorUnits: entry.amountMinorUnits,
              valueStyle: TextStyle(color: isDark ? Colors.white : context.appColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.3),
            ),
          ],
        ),
      ),
    );
  }
}
