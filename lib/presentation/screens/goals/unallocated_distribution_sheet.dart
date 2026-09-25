import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/domain/goal.dart';
import '../../../../core/domain/money.dart';
import '../../../../core/domain/transaction.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/services/goal_service.dart';
import '../../components/app_balance_display.dart';
import '../../providers/service_providers.dart';
import '../../providers/goal_providers.dart';

class UnallocatedDistributionSheet extends ConsumerStatefulWidget {
  final int initialUnallocatedBalance;
  final List<GoalProgress> goals;

  const UnallocatedDistributionSheet({
    Key? key,
    required this.initialUnallocatedBalance,
    required this.goals,
  }) : super(key: key);

  @override
  ConsumerState<UnallocatedDistributionSheet> createState() => _UnallocatedDistributionSheetState();
}

class _UnallocatedDistributionSheetState extends ConsumerState<UnallocatedDistributionSheet> {
  // Goal ID -> amount distributed to it in minor units
  final Map<String, int> _distributions = {};
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    for (final gp in widget.goals) {
      _distributions[gp.goal.id] = 0;
    }
  }

  int get _totalDistributed => _distributions.values.fold(0, (sum, val) => sum + val);
  int get _remainingUnallocated => widget.initialUnallocatedBalance - _totalDistributed;

  void _submit() async {
    if (_totalDistributed <= 0 || _totalDistributed > widget.initialUnallocatedBalance) return;

    setState(() => _isLoading = true);

    try {
      final goalService = ref.read(goalServiceProvider);
      final financialService = ref.read(financialServiceProvider);
      
      final goalsParentAccountId = await goalService.getGoalsCategoryAccountId();
      if (goalsParentAccountId == null) {
        throw Exception('Goals category account not found.');
      }

      for (final entry in _distributions.entries) {
        final amount = entry.value;
        if (amount > 0) {
          final goalId = entry.key;
          final goal = widget.goals.firstWhere((g) => g.goal.id == goalId).goal;
          
          final now = DateTime.now();
          final tx = FinancialTransaction(
            id: const Uuid().v4(),
            type: TransactionType.transfer,
            amount: Money(amount),
            date: now,
            title: 'Unallocated Distribution to ${goal.name}',
            createdAt: now,
            updatedAt: now,
          );
          
          await financialService.transferByAccount(
            transaction: tx,
            sourceAccountId: goalsParentAccountId,
            destinationAccountId: goal.accountId,
          );
        }
      }

      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isValid = _totalDistributed > 0 && _totalDistributed <= widget.initialUnallocatedBalance;

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.p24,
        right: AppSpacing.p24,
        top: AppSpacing.p24,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.p24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Distribute Unallocated', style: AppTypography.title),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.p16),
          
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Remaining:', style: AppTypography.body),
              AppBalanceDisplay(
                minorUnits: _remainingUnallocated,
                valueStyle: AppTypography.title.copyWith(
                  color: _remainingUnallocated < 0 ? context.appColors.textPrimary : context.appColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.p24),
          
          Column(
            children: widget.goals.map((gp) {
              final goalId = gp.goal.id;
              final currentDist = _distributions[goalId] ?? 0;
              final maxAllowed = currentDist + _remainingUnallocated;
              
              final divisions = maxAllowed > 0 ? 100 : 1;
              
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                        gp.goal.name,
                        style: AppTypography.body,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Slider(
                        value: currentDist.toDouble(),
                        min: 0,
                        max: maxAllowed > 0 ? maxAllowed.toDouble() : (currentDist > 0 ? currentDist.toDouble() : 1.0),
                        divisions: divisions,
                        activeColor: context.appColors.textPrimary,
                        inactiveColor: context.appColors.textPrimary,
                        onChanged: maxAllowed > 0 || currentDist > 0 ? (val) {
                          setState(() {
                            int newDist = val.round();
                            if (newDist > currentDist + _remainingUnallocated) {
                              newDist = currentDist + _remainingUnallocated;
                            }
                            _distributions[goalId] = newDist;
                          });
                        } : null,
                      ),
                    ),
                    SizedBox(
                      width: 60,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          (currentDist / 100).toStringAsFixed(0),
                          style: AppTypography.body,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          
          const SizedBox(height: AppSpacing.p32),
          ElevatedButton(
            onPressed: (isValid && !_isLoading) ? _submit : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: context.appColors.textPrimary,
              foregroundColor: context.appColors.background,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            child: _isLoading
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text('Confirm Distribution', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
