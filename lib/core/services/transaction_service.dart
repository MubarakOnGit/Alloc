import 'package:drift/drift.dart';
import '../database/repositories/transaction_repository.dart';
import '../domain/transaction.dart';

class TransactionHistoryEntry {
  final String id;
  final TransactionType type;
  final int amountMinorUnits;
  final DateTime date;
  final String? title;
  final String? sourceName;
  final String? destinationName;

  const TransactionHistoryEntry({
    required this.id,
    required this.type,
    required this.amountMinorUnits,
    required this.date,
    this.title,
    this.sourceName,
    this.destinationName,
  });
}

class TransactionService {
  final TransactionRepository _repository;

  TransactionService(this._repository);

  Stream<List<TransactionHistoryEntry>> watchTransactionHistory() {
    return _repository.watchTransactionHistoryData().map((rows) {
      final entries = <TransactionHistoryEntry>[];
      
      // Group rows by tx_id since we ordered by t.date DESC, t.created_at DESC
      // all rows for a given transaction will be adjacent, but using a map guarantees correctness.
      final groupedRows = <String, List<QueryRow>>{};
      final order = <String>[];
      
      for (final row in rows) {
        final txId = row.read<String>('tx_id');
        if (!groupedRows.containsKey(txId)) {
          groupedRows[txId] = [];
          order.add(txId);
        }
        groupedRows[txId]!.add(row);
      }
      
      for (final txId in order) {
        final txRows = groupedRows[txId]!;
        if (txRows.isEmpty) continue;
        
        final firstRow = txRows.first;
        final typeIndex = firstRow.read<int>('tx_type');
        final type = TransactionType.values[typeIndex];
        
        // Find source (le_amount < 0) and destination (le_amount > 0)
        QueryRow? sourceRow;
        QueryRow? destRow;
        
        for (final row in txRows) {
          final leAmount = row.read<int>('le_amount');
          if (leAmount < 0) {
            sourceRow = row;
          } else if (leAmount > 0) {
            destRow = row;
          }
        }
        
        final sourceName = sourceRow != null ? _resolveAccountName(sourceRow) : null;
        String? destName;
        
        if (type == TransactionType.income) {
          destName = null;
        } else {
          destName = destRow != null ? _resolveAccountName(destRow) : null;
        }
        
        entries.add(TransactionHistoryEntry(
          id: txId,
          type: type,
          amountMinorUnits: firstRow.read<int>('tx_amount'),
          date: DateTime.fromMillisecondsSinceEpoch(firstRow.read<int>('tx_date') * 1000, isUtc: true),
          title: firstRow.readNullable<String>('tx_title'),
          sourceName: sourceName,
          destinationName: destName,
        ));
      }
      
      return entries;
    });
  }

  String _resolveAccountName(QueryRow row) {
    final goalName = row.readNullable<String>('goal_name');
    if (goalName != null) return goalName;

    final catName = row.readNullable<String>('cat_name');
    if (catName != null) {
      // Keep special presentation for Unallocated Goals as requested
      return catName == 'Goals' ? 'Unallocated Goals' : catName;
    }

    return row.read<String>('acc_name');
  }
}
