import 'package:flutter_test/flutter_test.dart';
import 'package:alloc/core/services/export_data_service.dart';
import 'package:alloc/core/domain/transaction.dart';
import 'package:alloc/core/services/transaction_service.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';
import 'export_data_service_test.mocks.dart';

@GenerateMocks([TransactionService])
void main() {
  test('ExportDataService generateCsv creates correct CSV string', () async {
    final mockService = MockTransactionService();
    final exportService = ExportDataService(mockService);

    final entries = [
      TransactionHistoryEntry(
        id: '1',
        type: TransactionType.income,
        amountMinorUnits: 150000,
        date: DateTime(2023, 10, 1),
        title: 'Salary',
        sourceName: 'Employer',
        destinationName: 'Main',
      ),
      TransactionHistoryEntry(
        id: '2',
        type: TransactionType.expense,
        amountMinorUnits: -5000,
        date: DateTime(2023, 10, 2),
        title: 'Coffee',
        sourceName: 'Main',
        destinationName: 'Cafe',
      ),
    ];

    when(mockService.watchTransactionHistory()).thenAnswer((_) => Stream.value(entries));

    final csv = exportService.generateCsvString(entries);
    
    // Check headers
    expect(csv, contains('Date,Time,Type,Amount (Minor Units),Source,Destination,Note'));
    // Check first entry
    expect(csv, contains('2023-10-01,00:00:00,income,150000,Employer,Main,Salary'));
    // Check second entry
    expect(csv, contains('2023-10-02,00:00:00,expense,-5000,Main,Cafe,Coffee'));
  });
}
