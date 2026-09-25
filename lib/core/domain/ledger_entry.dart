/// Accounting convention:
/// - Positive amount means an increase in the internal Allocation/Category balance.
/// - Negative amount means a decrease in the internal Allocation/Category balance.
///
/// Example:
/// - Income: Credit internal category (Positive amount). External source is conceptually negative.
/// - Expense: Debit internal category (Negative amount). External sink is conceptually positive.
/// - Transfer: Debit source category (Negative amount), Credit destination category (Positive amount).
class LedgerEntry {
  final String id;
  final String transactionId;
  
  /// The account this entry affects. Can map to an internal Category or external entity.
  final String accountId;
  
  /// Signed minor units. 
  /// Positive = increase in account balance.
  /// Negative = decrease in account balance.
  final int amountMinorUnits;
  
  final DateTime createdAt;

  const LedgerEntry({
    required this.id,
    required this.transactionId,
    required this.accountId,
    required this.amountMinorUnits,
    required this.createdAt,
  });
}
