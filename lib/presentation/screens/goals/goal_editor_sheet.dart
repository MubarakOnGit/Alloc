import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/domain/goal.dart';
import '../../../../core/domain/money.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/services/goal_service.dart';
import '../../components/app_amount_field.dart';
import '../../providers/service_providers.dart';
import '../../providers/goal_providers.dart';

class GoalEditorSheet extends ConsumerStatefulWidget {
  final Goal? existingGoal;
  const GoalEditorSheet({Key? key, this.existingGoal}) : super(key: key);

  @override
  ConsumerState<GoalEditorSheet> createState() => _GoalEditorSheetState();
}

class _GoalEditorSheetState extends ConsumerState<GoalEditorSheet> {
  final _nameController = TextEditingController();
  Money? _targetAmount;
  DateTime? _deadline;
  bool _isLoading = false;

  final Map<String, int> _allocations = {};
  List<Goal> _existingGoals = [];
  String? _newGoalId;

  @override
  void initState() {
    super.initState();
    if (widget.existingGoal != null) {
      _nameController.text = widget.existingGoal!.name;
      _targetAmount = widget.existingGoal!.targetAmount;
      _deadline = widget.existingGoal!.deadline;
    } else {
      _newGoalId = const Uuid().v4();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _initializeAllocations(List<GoalProgress> currentGoals) {
    if (_allocations.isNotEmpty) return;

    _existingGoals = currentGoals.map((gp) => gp.goal).toList();
    for (final g in _existingGoals) {
      _allocations[g.id] = g.allocationBasisPoints;
    }

    if (widget.existingGoal == null && _newGoalId != null) {
      int currentSum = _allocations.values.fold(0, (sum, bp) => sum + bp);
      int remaining = 10000 - currentSum;
      _allocations[_newGoalId!] = remaining > 0 ? remaining : 0;
    }
  }

  int get _totalBasisPoints => _allocations.values.fold(0, (sum, bp) => sum + bp);

  void _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _targetAmount == null) return;
    if (_totalBasisPoints != 10000) return;

    setState(() => _isLoading = true);

    try {
      final goalService = ref.read(goalServiceProvider);
      
      if (widget.existingGoal == null) {
        final newGoal = Goal(
          id: _newGoalId!,
          accountId: const Uuid().v4(),
          name: name,
          targetAmount: _targetAmount!,
          allocationBasisPoints: _allocations[_newGoalId!] ?? 0,
          deadline: _deadline,
        );
        
        final toUpdate = _existingGoals.map((g) {
          return Goal(
            id: g.id,
            accountId: g.accountId,
            name: g.name,
            targetAmount: g.targetAmount,
            allocationBasisPoints: _allocations[g.id] ?? g.allocationBasisPoints,
            deadline: g.deadline,
          );
        }).toList();
        
        await goalService.saveAllGoals(toUpdate: toUpdate, toCreate: newGoal);
      } else {
        final updatedGoal = Goal(
          id: widget.existingGoal!.id,
          accountId: widget.existingGoal!.accountId,
          name: name,
          targetAmount: _targetAmount!,
          allocationBasisPoints: _allocations[widget.existingGoal!.id] ?? 0,
          deadline: _deadline,
        );
        
        final toUpdate = _existingGoals.map((g) {
          if (g.id == updatedGoal.id) return updatedGoal;
          return Goal(
            id: g.id,
            accountId: g.accountId,
            name: g.name,
            targetAmount: g.targetAmount,
            allocationBasisPoints: _allocations[g.id] ?? g.allocationBasisPoints,
            deadline: g.deadline,
          );
        }).toList();
        
        await goalService.updateGoals(toUpdate);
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

  void _delete() async {
    setState(() => _isLoading = true);
    try {
      final goalService = ref.read(goalServiceProvider);
      await goalService.deleteGoal(widget.existingGoal!.id);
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

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 10)),
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: const Color(0xFF34D399),
              onPrimary: Colors.black,
              surface: isDark ? const Color(0xFF151E2E) : Colors.white,
              onSurface: isDark ? Colors.white : Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _deadline = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final goalsAsync = ref.watch(goalsProgressProvider);
    final isEdit = widget.existingGoal != null;
    final isNameValid = _nameController.text.trim().isNotEmpty;
    final isValid = _targetAmount != null && isNameValid && _totalBasisPoints == 10000;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF151E2E) : context.appColors.surfaceElevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 12,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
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
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(isEdit ? 'Edit Goal' : 'Create Goal', style: TextStyle(color: isDark ? Colors.white : context.appColors.textPrimary, fontSize: 24, fontWeight: FontWeight.w700)),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withValues(alpha: 0.1) : context.appColors.border,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.close, size: 20, color: isDark ? Colors.white : context.appColors.textPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _nameController,
                style: TextStyle(color: isDark ? Colors.white : context.appColors.textPrimary, fontSize: 16),
                decoration: InputDecoration(
                  labelText: 'Goal Name',
                  labelStyle: TextStyle(color: isDark ? Colors.white.withValues(alpha: 0.5) : context.appColors.textSecondary),
                  filled: true,
                  fillColor: isDark ? const Color(0xFF1C1C1E) : context.appColors.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF34D399))),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              AppAmountField(
                initialValue: _targetAmount != null ? (_targetAmount!.minorUnits / 100).toStringAsFixed(2) : null,
                onChanged: (val) => setState(() => _targetAmount = val),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: Icon(Icons.calendar_today, size: 18, color: isDark ? Colors.white : context.appColors.textPrimary),
                      label: Text(
                        _deadline == null ? 'Set Deadline' : DateFormat.yMMMd().format(_deadline!),
                        style: TextStyle(color: isDark ? Colors.white : context.appColors.textPrimary),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        side: BorderSide(color: isDark ? Colors.white.withValues(alpha: 0.2) : context.appColors.border),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                  if (_deadline != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      icon: Icon(Icons.clear, color: isDark ? Colors.white : context.appColors.textPrimary),
                      onPressed: () => setState(() => _deadline = null),
                    ),
                  ]
                ],
              ),
              const SizedBox(height: 32),
              Text('Allocation Percentages', style: TextStyle(color: isDark ? Colors.white : context.appColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              goalsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Error loading goals', style: TextStyle(color: isDark ? Colors.white : context.appColors.textPrimary)),
                data: (goals) {
                  _initializeAllocations(goals);
                  final allIds = _allocations.keys.toList();
                  
                  return Column(
                    children: [
                      for (final id in allIds)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: Text(
                                  id == _newGoalId ? 'This Goal' : _existingGoals.firstWhere((g) => g.id == id).name,
                                  style: TextStyle(color: isDark ? Colors.white : context.appColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w500),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 4,
                                    activeTrackColor: const Color(0xFF34D399),
                                    inactiveTrackColor: isDark ? Colors.white.withValues(alpha: 0.1) : context.appColors.border,
                                    thumbColor: Colors.white,
                                    overlayColor: const Color(0xFF34D399).withValues(alpha: 0.2),
                                  ),
                                  child: Slider(
                                    value: (_allocations[id] ?? 0).toDouble(),
                                    min: 0,
                                    max: 10000,
                                    divisions: 100,
                                    onChanged: (val) {
                                      setState(() {
                                        _allocations[id] = val.round();
                                      });
                                    },
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 44,
                                child: Text(
                                  '${((_allocations[id] ?? 0) / 100).toStringAsFixed(0)}%',
                                  style: TextStyle(color: isDark ? Colors.white70 : context.appColors.textSecondary, fontSize: 14, fontWeight: FontWeight.w600),
                                  textAlign: TextAlign.end,
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1C1C1E) : context.appColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : context.appColors.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Total', style: TextStyle(color: isDark ? Colors.white70 : context.appColors.textSecondary, fontSize: 15, fontWeight: FontWeight.w500)),
                            Text(
                              '${(_totalBasisPoints / 100).toStringAsFixed(0)}%',
                              style: TextStyle(
                                color: _totalBasisPoints == 10000 ? const Color(0xFF34D399) : const Color(0xFFFB7185),
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: (isValid && !_isLoading) ? _submit : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF34D399),
                  foregroundColor: Colors.black,
                  disabledBackgroundColor: isDark ? Colors.white.withValues(alpha: 0.1) : context.appColors.border,
                  disabledForegroundColor: isDark ? Colors.white.withValues(alpha: 0.3) : context.appColors.textSecondary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                child: _isLoading
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                    : Text(isEdit ? 'Save Goal' : 'Create Goal', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
              if (isEdit) ...[
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _isLoading ? null : _delete,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text('Delete Goal', style: TextStyle(color: Color(0xFFFB7185), fontSize: 16, fontWeight: FontWeight.w600)),
                ),
              ]
            ],
          ),
        ),
      ),
    );
  }
}
