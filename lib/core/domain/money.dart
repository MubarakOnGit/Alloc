/// Represents a monetary value in minor units (e.g. fils, cents).
///
/// Money must use integer minor units everywhere. Never use double or floating
/// point values for financial calculations.
class Money {
  final int minorUnits;

  const Money(this.minorUnits);

  /// Helper for creating Money from a strictly positive or zero value.
  /// Throws if amount is negative. Useful for incoming API data that should be positive.
  factory Money.positive(int minorUnits) {
    if (minorUnits < 0) {
      throw ArgumentError.value(minorUnits, 'minorUnits', 'Must be non-negative');
    }
    return Money(minorUnits);
  }

  Money operator +(Money other) => Money(minorUnits + other.minorUnits);
  
  Money operator -(Money other) => Money(minorUnits - other.minorUnits);

  bool operator >(Money other) => minorUnits > other.minorUnits;
  
  bool operator <(Money other) => minorUnits < other.minorUnits;
  
  bool operator >=(Money other) => minorUnits >= other.minorUnits;
  
  bool operator <=(Money other) => minorUnits <= other.minorUnits;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Money && runtimeType == other.runtimeType && minorUnits == other.minorUnits;

  @override
  int get hashCode => minorUnits.hashCode;

  @override
  String toString() => 'Money($minorUnits)';
}
