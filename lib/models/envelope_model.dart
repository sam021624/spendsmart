class EnvelopeModel {
  final String id;
  final String name;
  final double budgetAmount;
  final double remainingAmount;
  final String type; // 'spending' or 'bill'
  final String category; // 'Needs', 'Wants', 'AI'
  final DateTime? dueDate;
  final bool isPaid;

  EnvelopeModel({
    required this.id,
    required this.name,
    required this.budgetAmount,
    required this.remainingAmount,
    this.type = 'spending',
    this.category = 'Needs',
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
    'dueDate': dueDate?.toIso8601String(),
    'isPaid': isPaid,
  };

  factory EnvelopeModel.fromMap(Map<String, dynamic> map) => EnvelopeModel(
    id: map['id'] ?? '',
    name: map['name'] ?? '',
    budgetAmount: (map['budgetAmount'] ?? 0).toDouble(),
    remainingAmount: (map['remainingAmount'] ?? 0).toDouble(),
    type: map['type'] ?? 'spending',
    category: map['category'] ?? 'Needs',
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
