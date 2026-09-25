import 'package:flutter_test/flutter_test.dart';
import 'package:alloc/core/domain/allocation_engine.dart';
import 'package:alloc/core/domain/allocation_node.dart';
import 'package:alloc/core/domain/money.dart';
import 'package:alloc/core/domain/percentage.dart';

void main() {
  late HierarchicalAllocationEngine engine;

  setUp(() {
    engine = HierarchicalAllocationEngine();
  });

  test('Flat allocation works exactly as before', () {
    final nodes = [
      AllocationNode(categoryId: 'A', percentage: Percentage(5000), sortOrder: 1),
      AllocationNode(categoryId: 'B', percentage: Percentage(2000), sortOrder: 2),
      AllocationNode(categoryId: 'C', percentage: Percentage(2000), sortOrder: 3),
      AllocationNode(categoryId: 'D', percentage: Percentage(1000), sortOrder: 4),
    ];

    final result = engine.allocate(Money(1000), nodes);

    expect(result, hasLength(4));
    expect(result.firstWhere((r) => r.categoryId == 'A').allocatedAmount, Money(500));
    expect(result.firstWhere((r) => r.categoryId == 'B').allocatedAmount, Money(200));
    expect(result.firstWhere((r) => r.categoryId == 'C').allocatedAmount, Money(200));
    expect(result.firstWhere((r) => r.categoryId == 'D').allocatedAmount, Money(100));
  });

  test('One-level nested hierarchy resolves correctly to leaves', () {
    // AED 1000
    // Necessities 50% = AED 500
    //   -> Rent 50% = AED 250
    //   -> Food 30% = AED 150
    //   -> Transport 20% = AED 100
    final nodes = [
      AllocationNode(
        categoryId: 'Necessities',
        percentage: Percentage(5000),
        children: [
          AllocationNode(categoryId: 'Rent', percentage: Percentage(5000)),
          AllocationNode(categoryId: 'Food', percentage: Percentage(3000)),
          AllocationNode(categoryId: 'Transport', percentage: Percentage(2000)),
        ],
      ),
      AllocationNode(categoryId: 'Personal', percentage: Percentage(5000)),
    ];

    final result = engine.allocate(Money(1000), nodes);

    // Parent 'Necessities' should NOT be in the results. Leaves are Rent, Food, Transport, Personal.
    expect(result, hasLength(4));
    expect(result.firstWhere((r) => r.categoryId == 'Rent').allocatedAmount, Money(250));
    expect(result.firstWhere((r) => r.categoryId == 'Food').allocatedAmount, Money(150));
    expect(result.firstWhere((r) => r.categoryId == 'Transport').allocatedAmount, Money(100));
    expect(result.firstWhere((r) => r.categoryId == 'Personal').allocatedAmount, Money(500));
    
    // Ensure total is 1000
    final total = result.fold(0, (sum, r) => sum + r.allocatedAmount.minorUnits);
    expect(total, 1000);
  });

  test('Three-level nested hierarchy resolves correctly', () {
    // AED 1000
    // Necessities 50% = AED 500
    //   -> Housing 60% = AED 300
    //      -> Rent 70% = AED 210
    //      -> Utilities 30% = AED 90
    //   -> Food 40% = AED 200
    final nodes = [
      AllocationNode(
        categoryId: 'Necessities',
        percentage: Percentage(5000),
        children: [
          AllocationNode(
            categoryId: 'Housing',
            percentage: Percentage(6000),
            children: [
              AllocationNode(categoryId: 'Rent', percentage: Percentage(7000)),
              AllocationNode(categoryId: 'Utilities', percentage: Percentage(3000)),
            ],
          ),
          AllocationNode(categoryId: 'Food', percentage: Percentage(4000)),
        ],
      ),
      AllocationNode(categoryId: 'Other', percentage: Percentage(5000)),
    ];

    final result = engine.allocate(Money(1000), nodes);

    expect(result.firstWhere((r) => r.categoryId == 'Rent').allocatedAmount, Money(210));
    expect(result.firstWhere((r) => r.categoryId == 'Utilities').allocatedAmount, Money(90));
    expect(result.firstWhere((r) => r.categoryId == 'Food').allocatedAmount, Money(200));
    
    final total = result.fold(0, (sum, r) => sum + r.allocatedAmount.minorUnits);
    expect(total, 1000);
  });

  test('Missing or invalid child rules (9999) trigger rejection', () {
    final nodes = [
      AllocationNode(
        categoryId: 'Necessities',
        percentage: Percentage(10000),
        children: [
          AllocationNode(categoryId: 'Rent', percentage: Percentage(5000)),
          AllocationNode(categoryId: 'Food', percentage: Percentage(4999)), // Total is 9999
        ],
      ),
    ];

    expect(
      () => engine.allocate(Money(1000), nodes),
      throwsA(isA<StateError>()),
    );
  });

  test('Child rules totaling 10001 trigger rejection', () {
    final nodes = [
      AllocationNode(
        categoryId: 'Necessities',
        percentage: Percentage(10000),
        children: [
          AllocationNode(categoryId: 'Rent', percentage: Percentage(5000)),
          AllocationNode(categoryId: 'Food', percentage: Percentage(5001)),
        ],
      ),
    ];

    expect(
      () => engine.allocate(Money(1000), nodes),
      throwsA(isA<StateError>()),
    );
  });

  test('Deterministic remainder is preserved at multiple deep levels', () {
    // Split AED 1000 by 33/33/34 at level 1 -> 333 / 333 / 334
    // Then the 333 split again by 33/33/34
    final nodes = [
      AllocationNode(
        categoryId: 'A',
        percentage: Percentage(3333),
        sortOrder: 1,
        children: [
          AllocationNode(categoryId: 'A1', percentage: Percentage(3333), sortOrder: 1),
          AllocationNode(categoryId: 'A2', percentage: Percentage(3333), sortOrder: 2),
          AllocationNode(categoryId: 'A3', percentage: Percentage(3334), sortOrder: 3),
        ],
      ),
      AllocationNode(categoryId: 'B', percentage: Percentage(3333), sortOrder: 2),
      AllocationNode(categoryId: 'C', percentage: Percentage(3334), sortOrder: 3),
    ];

    final result = engine.allocate(Money(1000), nodes);

    // Sum of leaf inputs must exactly equal total income
    final total = result.fold(0, (sum, r) => sum + r.allocatedAmount.minorUnits);
    expect(total, 1000, reason: 'Zero money creation or destruction');

    // Expected A total is 334 (base 333 + 1 remainder).
    // Splitting 334 by 3333/3333/3334 bps:
    // A1 = 111, A2 = 111, A3 = 111
    // Remainders: 334 - 333 = 1
    // Rounding gives 1 to A1.
    // So A1 = 112, A2 = 111, A3 = 111
    expect(result.firstWhere((r) => r.categoryId == 'A1').allocatedAmount, Money(112));
    expect(result.firstWhere((r) => r.categoryId == 'A2').allocatedAmount, Money(111));
    expect(result.firstWhere((r) => r.categoryId == 'A3').allocatedAmount, Money(111));
  });
}
