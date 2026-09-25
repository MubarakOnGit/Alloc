import 'money.dart';
import 'allocation_node.dart';

class AllocationResult {
  final String categoryId;
  final Money allocatedAmount;
  
  const AllocationResult(this.categoryId, this.allocatedAmount);
  
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AllocationResult && runtimeType == other.runtimeType && categoryId == other.categoryId && allocatedAmount == other.allocatedAmount;

  @override
  int get hashCode => categoryId.hashCode ^ allocatedAmount.hashCode;
  
  @override
  String toString() => 'AllocationResult($categoryId: $allocatedAmount)';
}

class HierarchicalAllocationEngine {
  /// Allocates income strictly according to the provided hierarchical rule tree.
  /// Enforces that the total percentage equals exactly 10000 basis points at each level.
  /// Throws if total != 10000 at any level with children, or if income is not strictly positive.
  List<AllocationResult> allocate(Money income, List<AllocationNode> nodes) {
    if (income.minorUnits <= 0) {
      throw ArgumentError.value(income, 'income', 'Must be strictly positive for allocation');
    }
    
    final results = <AllocationResult>[];
    _allocateRecursive(income.minorUnits, nodes, results);
    return results;
  }

  void _allocateRecursive(int amountToAllocate, List<AllocationNode> nodes, List<AllocationResult> results) {
    if (nodes.isEmpty) return;

    int totalBasisPoints = 0;
    for (var node in nodes) {
      totalBasisPoints += node.percentage.basisPoints;
    }
    if (totalBasisPoints != 10000) {
      throw StateError('Total allocation rules at this level must equal exactly 10000 basis points. Got $totalBasisPoints');
    }

    // Sort nodes deterministically by sortOrder, then by categoryId for tie-breaking.
    final sortedNodes = List<AllocationNode>.from(nodes)
      ..sort((a, b) {
        int orderDiff = a.sortOrder.compareTo(b.sortOrder);
        if (orderDiff != 0) return orderDiff;
        return a.categoryId.compareTo(b.categoryId);
      });

    final levelAllocations = <AllocationNode, int>{};
    int remainingAmount = amountToAllocate;

    // Calculate base allocation using integer division
    for (var node in sortedNodes) {
      // Amount = (amountToAllocate * basisPoints) / 10000
      int amount = (amountToAllocate * node.percentage.basisPoints) ~/ 10000;
      levelAllocations[node] = amount;
      remainingAmount -= amount;
    }

    // Distribute remainder 1 minor unit at a time to nodes in sorted order
    if (remainingAmount > 0) {
      int i = 0;
      while (remainingAmount > 0) {
        int idx = i % sortedNodes.length;
        if (sortedNodes[idx].percentage.basisPoints > 0) {
          final node = sortedNodes[idx];
          levelAllocations[node] = levelAllocations[node]! + 1;
          remainingAmount--;
        }
        i++;
      }
    }

    // For each node, if it's a leaf, add to results.
    // If it's a container, recurse with the allocated amount.
    for (var node in sortedNodes) {
      final allocatedAmount = levelAllocations[node]!;
      if (allocatedAmount > 0) {
        if (node.isLeaf) {
          results.add(AllocationResult(node.categoryId, Money(allocatedAmount)));
        } else {
          _allocateRecursive(allocatedAmount, node.children, results);
        }
      }
    }
  }
}
