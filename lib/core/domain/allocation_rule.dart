import 'percentage.dart';

class AllocationRule {
  final String id;
  final String categoryId;
  final Percentage percentage;
  
  /// A sort order if we want deterministic sorting that isn't alphabetical by ID.
  final int sortOrder;

  const AllocationRule({
    required this.id,
    required this.categoryId,
    required this.percentage,
    this.sortOrder = 0,
  });
}
