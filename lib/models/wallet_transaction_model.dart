import 'package:cloud_firestore/cloud_firestore.dart';

enum WalletTransactionType { income, expense }

class WalletTransactionModel {
  final String id;
  final WalletTransactionType type;
  final double amount;
  final String description;
  final DateTime date;
  final DateTime createdAt;

  WalletTransactionModel({
    required this.id,
    required this.type,
    required this.amount,
    required this.description,
    required this.date,
    required this.createdAt,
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
    );
  }

  Map<String, dynamic> toMap() => {
    'type': type.name,
    'amount': amount,
    'description': description,
    'date': Timestamp.fromDate(date),
    'createdAt': FieldValue.serverTimestamp(),
  };
}
