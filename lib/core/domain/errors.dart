class InsufficientBalanceException implements Exception {
  final String message;
  InsufficientBalanceException(this.message);
  @override
  String toString() => 'InsufficientBalanceException: $message';
}

class InvalidCategoryException implements Exception {
  final String message;
  InvalidCategoryException(this.message);
  @override
  String toString() => 'InvalidCategoryException: $message';
}

class InvalidAllocationException implements Exception {
  final String message;
  InvalidAllocationException(this.message);
  @override
  String toString() => 'InvalidAllocationException: $message';
}

class AccountMissingException implements Exception {
  final String message;
  AccountMissingException(this.message);
  @override
  String toString() => 'AccountMissingException: $message';
}
