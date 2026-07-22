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
    this.isPaid = false,
    this.fundedFromWalletId,
    this.paidFromWalletId,
    this.paidWalletTransactionId,
    this.paidAt,
    this.lastRolloverAmount,
  });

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
    dueDate: map['dueDate'] != null ? DateTime.parse(map['dueDate']) : null,
    fundedFromWalletId: map['fundedFromWalletId'],
    paidFromWalletId: map['paidFromWalletId'],
    paidWalletTransactionId: map['paidWalletTransactionId'],
    paidAt: map['paidAt'] != null ? DateTime.parse(map['paidAt']) : null,
    lastRolloverAmount: (map['lastRolloverAmount'] as num?)?.toDouble(),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EnvelopeModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
