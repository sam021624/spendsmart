import 'package:cloud_firestore/cloud_firestore.dart';

class BillModel {
  final String id;
  final String envelopeId; // New field to bind to the envelope
  final String name;
  final double amount;
  final double paidAmount;
  final DateTime dueDate;
  final bool isPaid;

  BillModel({
    required this.id,
    required this.envelopeId,
    required this.name,
    required this.amount,
    this.paidAmount = 0.0,
    required this.dueDate,
    this.isPaid = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'envelopeId': envelopeId,
      'name': name,
      'amount': amount,
      'paidAmount': paidAmount,
      'dueDate': dueDate.toIso8601String(),
      'isPaid': isPaid,
    };
  }

  factory BillModel.fromMap(Map<String, dynamic> map, String docId) {
    DateTime parsedDate;

    if (map['dueDate'] is Timestamp) {
      parsedDate = (map['dueDate'] as Timestamp).toDate();
    } else if (map['dueDate'] is String) {
      parsedDate = DateTime.parse(map['dueDate']);
    } else {
      parsedDate = DateTime.now(); // Fallback
    }

    return BillModel(
      id: docId,
      envelopeId: map['envelopeId'] ?? '',
      name: map['name'] ?? '',
      amount: (map['amount'] ?? 0.0).toDouble(),
      paidAmount: (map['paidAmount'] ?? 0.0).toDouble(),
      dueDate: parsedDate,
      isPaid: map['isPaid'] ?? false,
    );
  }
}
