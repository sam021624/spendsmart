import 'package:cloud_firestore/cloud_firestore.dart';

enum PaymentStatus { pending, paid, failed }

class PaymentTransactionModel {
  final String txId;
  final String plan;
  final String planName;
  final double amount;
  final String currency;
  final PaymentStatus status;
  final String? paymongoPaymentId;
  final DateTime createdAt;
  final DateTime? paidAt;
  final DateTime? subscriptionExpiry;

  PaymentTransactionModel({
    required this.txId,
    required this.plan,
    required this.planName,
    required this.amount,
    required this.currency,
    required this.status,
    this.paymongoPaymentId,
    required this.createdAt,
    this.paidAt,
    this.subscriptionExpiry,
  });

  factory PaymentTransactionModel.fromMap(Map<String, dynamic> map) {
    return PaymentTransactionModel(
      txId: map['txId'] ?? '',
      plan: map['plan'] ?? '',
      planName: map['planName'] ?? '',
      amount: (map['amount'] ?? 0.0).toDouble(),
      currency: map['currency'] ?? 'PHP',
      status: PaymentStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => PaymentStatus.pending,
      ),
      paymongoPaymentId: map['paymongoPaymentId'],
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      paidAt: (map['paidAt'] as Timestamp?)?.toDate(),
      subscriptionExpiry: (map['subscriptionExpiry'] as Timestamp?)?.toDate(),
    );
  }
}
