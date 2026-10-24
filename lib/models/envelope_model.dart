import 'package:cloud_firestore/cloud_firestore.dart';

class EnvelopeModel {
  final String id;
  final String name;
  final double budgetAmount;
  final double remainingAmount;
  final String type; // 'spending' or 'bill'
  final String category; // 'Food', 'Transport', 'Shopping', etc.
  final String classification; // 'needs' or 'wants'
  final String resetPeriod; // 'daily', 'weekly', 'bi-weekly', 'monthly'
  final DateTime? dueDate;
  final DateTime createdAt;
  final bool isRecurringTemplate;
  final bool isRecurringOccurrence;
  final bool recurrenceActive;
  final int? recurrenceDay;
  final bool isPaid;
  final String? fundedFromWalletId; // wallet that funded this envelope
  final String? paidFromWalletId; // wallet used to pay this bill
  final String? paidWalletTransactionId; // transaction ID in that wallet
  final DateTime? paidAt; // when this bill was paid
  final double? lastRolloverAmount; // amount carried from previous period

  EnvelopeModel({
    required this.id,
    required this.name,
    required this.budgetAmount,
    required this.remainingAmount,
    this.type = 'spending',
    this.category = 'Other',
    this.classification = 'needs',
    this.resetPeriod = 'monthly',
    this.dueDate,
    DateTime? createdAt,
    this.isRecurringTemplate = false,
    this.isRecurringOccurrence = false,
    this.recurrenceActive = false,
    this.recurrenceDay,
    this.isPaid = false,
    this.fundedFromWalletId,
    this.paidFromWalletId,
    this.paidWalletTransactionId,
    this.paidAt,
    this.lastRolloverAmount,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'budgetAmount': budgetAmount,
    'remainingAmount': remainingAmount,
    'type': type,
    'category': category,
    'classification': classification,
    'resetPeriod': resetPeriod,
    'dueDate': dueDate?.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
    'isRecurringTemplate': isRecurringTemplate,
    'isRecurringOccurrence': isRecurringOccurrence,
    'recurrenceActive': recurrenceActive,
    'recurrenceDay': recurrenceDay,
    'isPaid': isPaid,
    'fundedFromWalletId': fundedFromWalletId,
    'paidFromWalletId': paidFromWalletId,
    'paidWalletTransactionId': paidWalletTransactionId,
    'paidAt': paidAt?.toIso8601String(),
    'lastRolloverAmount': lastRolloverAmount,
  };

  factory EnvelopeModel.fromMap(Map<String, dynamic> map) => EnvelopeModel(
    id: map['id'] ?? '',
    name: map['name'] ?? '',
    budgetAmount: (map['budgetAmount'] ?? 0).toDouble(),
    remainingAmount: (map['remainingAmount'] ?? 0).toDouble(),
    type: map['type'] ?? 'spending',
    category: map['category'] ?? 'Other',
    classification: map['classification'] ?? 'needs',
    resetPeriod: map['resetPeriod'] ?? 'monthly',
    isPaid: map['isPaid'] ?? false,
    dueDate: _asDateTime(map['dueDate']),
    createdAt: _asDateTime(map['createdAt']),
    isRecurringTemplate: map['isRecurringTemplate'] ?? false,
    isRecurringOccurrence: map['isRecurringOccurrence'] ?? false,
    recurrenceActive: map['recurrenceActive'] ?? false,
    recurrenceDay: (map['recurrenceDay'] as num?)?.toInt(),
    fundedFromWalletId: map['fundedFromWalletId'],
    paidFromWalletId: map['paidFromWalletId'],
    paidWalletTransactionId: map['paidWalletTransactionId'],
    paidAt: _asDateTime(map['paidAt']),
    lastRolloverAmount: (map['lastRolloverAmount'] as num?)?.toDouble(),
  );

  static DateTime? _asDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EnvelopeModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
