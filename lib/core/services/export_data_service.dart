import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';

import '../services/transaction_service.dart';
import '../../presentation/providers/service_providers.dart';

class ExportDataService {
  final TransactionService _transactionService;

  ExportDataService(this._transactionService);

  Future<void> exportTransactionsToCsv() async {
    // Get the current snapshot from the stream
    final history = await _transactionService.watchTransactionHistory().first;
    
    if (history.isEmpty) {
      throw Exception('No transactions to export.');
    }

    final csvString = generateCsvString(history);

    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/alloc_transactions_export.csv');
    await file.writeAsString(csvString);

    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'Alloc Transactions Export',
    );
  }

  String generateCsvString(List<TransactionHistoryEntry> history) {
    final StringBuffer csvBuffer = StringBuffer();
    csvBuffer.writeln('Date,Time,Type,Amount (Minor Units),Source,Destination,Note');

    final dateFormat = DateFormat('yyyy-MM-dd');
    final timeFormat = DateFormat('HH:mm:ss');

    for (final entry in history) {
      final dateStr = dateFormat.format(entry.date);
      final timeStr = timeFormat.format(entry.date);
      final typeStr = entry.type.name;
      final amount = entry.amountMinorUnits.toString();
      final source = _escapeCsv(entry.sourceName ?? '');
      final destination = _escapeCsv(entry.destinationName ?? '');
      final note = _escapeCsv(entry.title ?? '');

      csvBuffer.writeln('$dateStr,$timeStr,$typeStr,$amount,$source,$destination,$note');
    }
    
    return csvBuffer.toString();
  }

  String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      final escaped = value.replaceAll('"', '""');
      return '"$escaped"';
    }
    return value;
  }
}

final exportDataServiceProvider = Provider<ExportDataService>((ref) {
  return ExportDataService(ref.watch(transactionServiceProvider));
});
