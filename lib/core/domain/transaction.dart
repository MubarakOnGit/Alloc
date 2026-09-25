import 'money.dart';

enum TransactionType {
  income,
  expense,
  transfer,
}

class FinancialTransaction {
  final String id;
  final TransactionType type;
  
  /// The absolute amount of the transaction. Must be strictly positive for valid transactions.
  final Money amount;
  
  final DateTime date;
  final String? title;
  
  /// For income/expense, this is the affected category.
  /// For transfer, this is the source category.
  final String? categoryId;
  
  /// For transfer, this is the destination category.
  final String? destinationCategoryId;
  
  final DateTime createdAt;
  final DateTime updatedAt;

  const FinancialTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.date,
    this.title,
    this.categoryId,
    this.destinationCategoryId,
    required this.createdAt,
    required this.updatedAt,
  });
}
