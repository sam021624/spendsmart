class EnvelopeModel {
  final String id;
  final String name;
  final double budgetAmount;
  final double remainingAmount;
  final String type; // 'spending' or 'bill'
  final String category; // 'Food', 'Transport', 'Shopping', etc.
  final String resetPeriod; // 'daily', 'weekly', 'bi-weekly', 'monthly'
  final DateTime? dueDate;
  final bool isPaid;

  EnvelopeModel({
    required this.id,
    required this.name,
    required this.budgetAmount,
    required this.remainingAmount,
    this.type = 'spending',
    this.category = 'Other',
    this.resetPeriod = 'monthly',
    this.dueDate,
    this.isPaid = false,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'budgetAmount': budgetAmount,
    'remainingAmount': remainingAmount,
    'type': type,
    'category': category,
    'resetPeriod': resetPeriod,
    'dueDate': dueDate?.toIso8601String(),
    'isPaid': isPaid,
  };

  factory EnvelopeModel.fromMap(Map<String, dynamic> map) => EnvelopeModel(
    id: map['id'] ?? '',
    name: map['name'] ?? '',
    budgetAmount: (map['budgetAmount'] ?? 0).toDouble(),
    remainingAmount: (map['remainingAmount'] ?? 0).toDouble(),
    type: map['type'] ?? 'spending',
    category: map['category'] ?? 'Other',
    resetPeriod: map['resetPeriod'] ?? 'monthly',
    isPaid: map['isPaid'] ?? false,
    dueDate: map['dueDate'] != null ? DateTime.parse(map['dueDate']) : null,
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
