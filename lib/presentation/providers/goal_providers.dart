import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'service_providers.dart';
import '../../core/services/goal_service.dart';

final goalsProgressProvider = StreamProvider<List<GoalProgress>>((ref) {
  final goalService = ref.watch(goalServiceProvider);
  return goalService.watchGoalsProgress();
});

final unallocatedGoalsBalanceProvider = StreamProvider<int>((ref) {
  final goalService = ref.watch(goalServiceProvider);
  return goalService.watchUnallocatedGoalBalance();
});
