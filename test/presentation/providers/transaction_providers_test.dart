import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:alloc/presentation/providers/transaction_providers.dart';
import 'package:alloc/core/services/transaction_service.dart';
import 'package:alloc/core/domain/transaction.dart';

void main() {
  test('transactionSearchQueryProvider defaults to empty string', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(transactionSearchQueryProvider), '');
  });

  test('transactionSearchQueryProvider updates its state', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(transactionSearchQueryProvider.notifier).setQuery('Salary');
    expect(container.read(transactionSearchQueryProvider), 'Salary');
  });
}
