import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/domain/transaction.dart';
import '../../../core/services/transaction_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../components/app_balance_display.dart';

class TransactionDetailSheet extends StatelessWidget {
  final TransactionHistoryEntry entry;

  const TransactionDetailSheet({Key? key, required this.entry}) : super(key: key);

  static void show(BuildContext context, TransactionHistoryEntry entry) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TransactionDetailSheet(entry: entry),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMMM d, yyyy');
    final timeFormat = DateFormat('HH:mm');
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF151E2E) : context.appColors.surfaceElevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(
            left: 24,
            right: 24,
            top: 12,
            bottom: 48,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 48,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.2) : context.appColors.textPrimary.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 32),
              _buildHeader(context, isDark),
              const SizedBox(height: 40),
              AppBalanceDisplay(
                minorUnits: entry.amountMinorUnits,
                valueStyle: TextStyle(
                  color: isDark ? Colors.white : context.appColors.textPrimary, 
                  fontSize: 48, 
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 40),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1C1C1E) : context.appColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : context.appColors.border),
                ),
                child: Column(
                  children: [
                    _buildDetailRow(context, 'Date', dateFormat.format(entry.date), isDark),
                    _buildDetailRow(context, 'Time', timeFormat.format(entry.date), isDark, isLast: entry.title == null || entry.title!.isEmpty),
                    if (entry.title != null && entry.title!.isNotEmpty)
                      _buildDetailRow(context, 'Note', entry.title!, isDark, isLast: true),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1C1C1E) : context.appColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : context.appColors.border),
                ),
                child: _buildSourceDest(context, isDark),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isDark) {
    IconData icon = Icons.help_outline;
    String typeStr = 'Unknown';
    Gradient gradient = const LinearGradient(colors: [Colors.grey, Colors.grey]);

    switch (entry.type) {
      case TransactionType.income:
        icon = Icons.arrow_downward_rounded;
        typeStr = 'Income';
        gradient = const LinearGradient(colors: [Color(0xFF86EFAC), Color(0xFF4ADE80)]);
        break;
      case TransactionType.expense:
        icon = Icons.shopping_bag_outlined;
        typeStr = 'Expense';
        gradient = const LinearGradient(colors: [Color(0xFFF9A8D4), Color(0xFFF472B6)]);
        break;
      case TransactionType.transfer:
        icon = Icons.swap_horiz_rounded;
        typeStr = 'Transfer';
        gradient = const LinearGradient(colors: [Color(0xFF93C5FD), Color(0xFF60A5FA)]);
        break;
    }

    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            gradient: gradient,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: gradient.colors.first.withValues(alpha: 0.3),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: 28),
        ),
        const SizedBox(width: 16),
        Text(
          typeStr,
          style: TextStyle(
            color: isDark ? Colors.white : context.appColors.textPrimary,
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(BuildContext context, String label, String value, bool isDark, {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: isDark ? Colors.white54 : context.appColors.textSecondary, fontSize: 15, fontWeight: FontWeight.w500)),
          Text(value, style: TextStyle(color: isDark ? Colors.white : context.appColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildSourceDest(BuildContext context, bool isDark) {
    if (entry.type == TransactionType.income) {
      return _buildDetailRow(context, 'Source', entry.sourceName ?? 'Unknown', isDark, isLast: true);
    } else if (entry.type == TransactionType.expense) {
      return Column(
        children: [
          _buildDetailRow(context, 'Category', entry.sourceName ?? 'Unknown', isDark),
          _buildDetailRow(context, 'Destination', entry.destinationName ?? 'Unknown', isDark, isLast: true),
        ],
      );
    } else {
      return Column(
        children: [
          _buildDetailRow(context, 'From', entry.sourceName ?? 'Unknown', isDark),
          _buildDetailRow(context, 'To', entry.destinationName ?? 'Unknown', isDark, isLast: true),
        ],
      );
    }
  }
}
