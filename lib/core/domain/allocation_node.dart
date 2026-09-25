import 'percentage.dart';

/// Represents a node in the hierarchical allocation tree.
class AllocationNode {
  final String categoryId;
  final Percentage percentage;
  final int sortOrder;
  
  /// Child nodes for this category. Empty if this is a spendable leaf.
  final List<AllocationNode> children;

  const AllocationNode({
    required this.categoryId,
    required this.percentage,
    this.sortOrder = 0,
    this.children = const [],
  });

  bool get isLeaf => children.isEmpty;

  @override
  String toString() {
    return 'AllocationNode($categoryId, ${percentage.basisPoints} bps, ${children.length} children)';
  }
}
