import 'package:cloud_firestore/cloud_firestore.dart';

class TransactionModel {
  final String id;
  final String productName;
  final double amount;
  final DateTime date;
  final String? walletId;
  final String? walletName;
  final String? envelopeId;
  final String? source;
  final String? importSource;
  final String? linkedBankId;
  final String? linkedBankTransactionId;

  bool get isSimulatorLinkedBankTransaction =>
      source == 'bank' &&
      importSource == 'simulator' &&
      linkedBankTransactionId != null &&
      linkedBankTransactionId!.isNotEmpty;

  TransactionModel({
    required this.id,
    required this.productName,
    required this.amount,
    required this.date,
    this.walletId,
    this.walletName,
    this.envelopeId,
    this.source,
    this.importSource,
    this.linkedBankId,
    this.linkedBankTransactionId,
  });

  factory TransactionModel.fromMap(Map<String, dynamic> map) {
    return TransactionModel(
      id: map['id'] ?? '',
      productName: map['productName'] ?? map['name'] ?? 'Unknown',
      amount: (map['amount'] ?? 0.0).toDouble(),
      date:
          (map['timestamp'] as Timestamp?)?.toDate() ??
          (map['createdAt'] as Timestamp?)?.toDate() ??
          DateTime.now(),
      walletId: map['walletId'] as String?,
      walletName: map['walletName'] as String?,
      envelopeId: map['envelopeId'] as String?,
      source: map['source'] as String?,
      importSource: map['importSource'] as String?,
      linkedBankId: map['linkedBankId'] as String?,
      linkedBankTransactionId: map['linkedBankTransactionId'] as String?,
    );
  }
}
