import 'dart:io';

import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:spendsmart/views/insights/widgets/transaction_history_widget.dart';

class ExportService {
  /// Exports transactions to a CSV file and opens the share sheet.
  ///
  /// The CSV has columns: Date, Time, Description, Type, Amount, Wallet.
  /// Excel can open .csv files natively.
  static Future<void> exportTransactionsToCSV({
    required List<TransactionWithWallet> transactions,
    required String periodLabel,
  }) async {
    final rows = <List<dynamic>>[
      // Header row
      ['Date', 'Time', 'Description', 'Type', 'Amount (PHP)', 'Wallet'],
    ];

    for (final t in transactions) {
      final tx = t.transaction;
      rows.add([
        DateFormat('yyyy-MM-dd').format(tx.date),
        DateFormat('HH:mm').format(tx.date),
        tx.description,
        tx.type.name,
        tx.amount.toStringAsFixed(2),
        t.walletName,
      ]);
    }

    final csv = const ListToCsvConverter().convert(rows);

    // Write to temp file
    final dir = await getTemporaryDirectory();
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final fileName =
        'spendsmart_${periodLabel.toLowerCase().replaceAll(' ', '_')}_$timestamp.csv';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(csv);

    // Share via system share sheet
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'SpendSmart Transactions - $periodLabel',
    );
  }
}
