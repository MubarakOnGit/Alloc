import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../providers/goal_providers.dart';
import '../../components/app_balance_display.dart';
import '../../components/app_loading_state.dart';
import '../../components/app_empty_state.dart';
import 'goal_editor_sheet.dart';
import 'unallocated_distribution_sheet.dart';

class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsAsync = ref.watch(goalsProgressProvider);
    final unallocatedAsync = ref.watch(unallocatedGoalsBalanceProvider);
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
                child: goalsAsync.when(
                  loading: () => const AppLoadingState(),
                  error: (err, stack) => Center(child: Text('Error: $err', style: const TextStyle(color: Colors.white))),
                  data: (goals) {
                    return CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                            child: unallocatedAsync.when(
                              data: (balance) {
                                if (balance <= 0) return const SizedBox.shrink();
                                return Container(
                                  padding: const EdgeInsets.all(20),
                                  margin: const EdgeInsets.only(bottom: 24),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF151E2E) : context.appColors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.06) : context.appColors.border),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('Unallocated Goal Balance',
                                              style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500)),
                                          const SizedBox(height: 8),
                                          AppBalanceDisplay(
                                            minorUnits: balance,
                                            valueStyle: const TextStyle(color: Color(0xFF34D399), fontSize: 24, fontWeight: FontWeight.w800),
                                          ),
                                        ],
                                      ),
                                      if (goals.isNotEmpty)
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFF34D399),
                                            foregroundColor: Colors.black,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                            elevation: 0,
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                          ),
                                          onPressed: () {
                                            showModalBottomSheet(
                                              context: context,
                                              isScrollControlled: true,
                                              backgroundColor: Colors.transparent,
                                              builder: (_) => UnallocatedDistributionSheet(
                                                initialUnallocatedBalance: balance,
                                                goals: goals,
                                              ),
                                            );
                                          },
                                          child: const Text('Distribute', style: TextStyle(fontWeight: FontWeight.bold)),
                                        ),
                                    ],
                                  ),
                                );
                              },
                              loading: () => const SizedBox.shrink(),
                              error: (_, __) => const SizedBox.shrink(),
                            ),
                          ),
                        ),
                        if (goals.isEmpty)
                          const SliverFillRemaining(
                            child: AppEmptyState(
                              icon: Icons.track_changes_outlined,
                              title: 'No goals yet',
                              subtitle: 'Create a goal to start allocating funds.',
                            ),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final gp = goals[index];
                                  final deadlineStr = gp.goal.deadline != null 
                                      ? DateFormat('MMM d, yyyy').format(gp.goal.deadline!) 
                                      : null;

                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 16),
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: isDark ? const Color(0xFF1C1C1E) : context.appColors.surfaceElevated,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : context.appColors.border),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                gp.goal.name,
                                                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            GestureDetector(
                                              onTap: () {
                                                showModalBottomSheet(
                                                  context: context,
                                                  isScrollControlled: true,
                                                  backgroundColor: Colors.transparent,
                                                  builder: (_) => GoalEditorSheet(existingGoal: gp.goal),
                                                );
                                              },
                                              child: Container(
                                                padding: const EdgeInsets.all(6),
                                                decoration: BoxDecoration(
                                                  color: Colors.white.withValues(alpha: 0.05),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: const Icon(Icons.more_horiz, size: 20, color: Colors.white70),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              'Allocation: ${(gp.goal.allocationBasisPoints / 100).toStringAsFixed(0)}%',
                                              style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13, fontWeight: FontWeight.w500),
                                            ),
                                            if (deadlineStr != null)
                                              Text(
                                                'Deadline: $deadlineStr',
                                                style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13, fontWeight: FontWeight.w500),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 24),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          crossAxisAlignment: CrossAxisAlignment.baseline,
                                          textBaseline: TextBaseline.alphabetic,
                                          children: [
                                            Expanded(
                                              child: Wrap(
                                                crossAxisAlignment: WrapCrossAlignment.center,
                                                children: [
                                                  AppBalanceDisplay(
                                                    minorUnits: gp.currentBalanceMinorUnits,
                                                    valueStyle: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700),
                                                  ),
                                                  Padding(
                                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                                    child: Text('/', style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 18)),
                                                  ),
                                                  AppBalanceDisplay(
                                                    minorUnits: gp.goal.targetAmount.minorUnits,
                                                    valueStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 18, fontWeight: FontWeight.w500),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Text(
                                              '${(gp.progressRatio * 100).toStringAsFixed(1)}%',
                                              style: const TextStyle(color: Color(0xFF34D399), fontSize: 16, fontWeight: FontWeight.w700),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        Container(
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: isDark ? const Color(0xFF2C2C2E) : context.appColors.border,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          alignment: Alignment.centerLeft,
                                          child: FractionallySizedBox(
                                            widthFactor: gp.progressRatio.clamp(0.0, 1.0),
                                            child: Container(
                                              decoration: BoxDecoration(
                                                gradient: const LinearGradient(colors: [Color(0xFF34D399), Color(0xFF5EEAD4)]),
                                                borderRadius: BorderRadius.circular(4),
                                                boxShadow: [
                                                  BoxShadow(color: const Color(0xFF34D399).withValues(alpha: 0.3), blurRadius: 4, offset: const Offset(0, 1))
                                                ]
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                                childCount: goals.length,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => const GoalEditorSheet(),
          );
        },
        backgroundColor: const Color(0xFF1C1C1E),
        foregroundColor: Colors.white,
        child: const Icon(Icons.add_rounded),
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
            'Goals',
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
}
