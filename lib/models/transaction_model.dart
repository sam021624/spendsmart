import 'package:cloud_firestore/cloud_firestore.dart';

class TransactionModel {
  final String id;
  final String productName;
  final double amount;
  final DateTime date;
  final String? walletId;
  final String? walletName;
  final String? envelopeId;

  TransactionModel({
    required this.id,
    required this.productName,
    required this.amount,
    required this.date,
    this.walletId,
    this.walletName,
    this.envelopeId,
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
    );
  }
}
