import 'package:cloud_firestore/cloud_firestore.dart';

enum WalletTransactionType { income, expense }

class WalletTransactionModel {
  final String id;
  final WalletTransactionType type;
  final double amount;
  final String description;
  final DateTime date;
  final DateTime createdAt;
  final String? envelopeId;
  final String? operationType;
  final String? rootTransactionId;

  WalletTransactionModel({
    required this.id,
    required this.type,
    required this.amount,
    required this.description,
    required this.date,
    required this.createdAt,
    this.envelopeId,
    this.operationType,
    this.rootTransactionId,
  });

  factory WalletTransactionModel.fromMap(Map<String, dynamic> map, String id) {
    return WalletTransactionModel(
      id: id,
      type: WalletTransactionType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => WalletTransactionType.expense,
      ),
      amount: (map['amount'] ?? 0.0).toDouble(),
      description: map['description'] ?? '',
      date: (map['date'] as Timestamp).toDate(),
      createdAt: map['createdAt'] != null
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      envelopeId: map['envelopeId'] as String?,
      operationType: map['operationType'] as String?,
      rootTransactionId: map['rootTransactionId'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
    'type': type.name,
    'amount': amount,
    'description': description,
    'date': Timestamp.fromDate(date),
    'createdAt': FieldValue.serverTimestamp(),
    if (envelopeId != null) 'envelopeId': envelopeId,
    if (operationType != null) 'operationType': operationType,
    if (rootTransactionId != null) 'rootTransactionId': rootTransactionId,
  };
}
