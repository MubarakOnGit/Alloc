import 'money.dart';

class Goal {
  final String id;
  final String accountId;
  final String name;
  final Money targetAmount;
  final int allocationBasisPoints;
  final DateTime? deadline;

  const Goal({
    required this.id,
    required this.accountId,
    required this.name,
    required this.targetAmount,
    required this.allocationBasisPoints,
    this.deadline,
  });
}
