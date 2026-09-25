/// Represents a percentage value in basis points (1/100th of a percent).
///
/// Example:
/// 100.00% = 10000
/// 50.00% = 5000
/// 33.33% = 3333
class Percentage {
  final int basisPoints;

  const Percentage(this.basisPoints);

  /// Creates a percentage, ensuring it is within 0-10000 (0% to 100%).
  factory Percentage.valid(int basisPoints) {
    if (basisPoints < 0 || basisPoints > 10000) {
      throw ArgumentError.value(
        basisPoints, 
        'basisPoints', 
        'Must be between 0 and 10000',
      );
    }
    return Percentage(basisPoints);
  }

  Percentage operator +(Percentage other) => Percentage(basisPoints + other.basisPoints);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Percentage && runtimeType == other.runtimeType && basisPoints == other.basisPoints;

  @override
  int get hashCode => basisPoints.hashCode;

  @override
  String toString() => 'Percentage($basisPoints)';
}
