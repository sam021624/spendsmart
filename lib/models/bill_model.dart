import 'package:cloud_firestore/cloud_firestore.dart';

class BillModel {
  final String id;
  final String envelopeId;
  final String name;
  final double amount;
  final double paidAmount;
  final DateTime dueDate;
  final DateTime createdAt;
  final bool isPaid;

  BillModel({
    required this.id,
    required this.envelopeId,
    required this.name,
    required this.amount,
    this.paidAmount = 0.0,
    required this.dueDate,
    DateTime? createdAt,
    this.isPaid = false,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'envelopeId': envelopeId,
      'name': name,
      'amount': amount,
      'paidAmount': paidAmount,
      'dueDate': dueDate.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'isPaid': isPaid,
    };
  }

  factory BillModel.fromMap(Map<String, dynamic> map, String docId) {
    return BillModel(
      id: docId,
      envelopeId: map['envelopeId'] ?? '',
      name: map['name'] ?? '',
      amount: (map['amount'] ?? 0.0).toDouble(),
      paidAmount: (map['paidAmount'] ?? 0.0).toDouble(),
      dueDate: _asDateTime(map['dueDate']) ?? DateTime.now(),
      createdAt: _asDateTime(map['createdAt']) ?? DateTime.now(),
      isPaid: map['isPaid'] ?? false,
    );
  }

  static DateTime? _asDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
