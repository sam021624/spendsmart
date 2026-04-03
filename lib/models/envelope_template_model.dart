class EnvelopeTemplateModel {
  final String id;
  final String name;
  final String category;
  final String emoji;

  EnvelopeTemplateModel({
    required this.id,
    required this.name,
    required this.category,
    required this.emoji,
  });

  factory EnvelopeTemplateModel.fromMap(Map<String, dynamic> map, String id) {
    return EnvelopeTemplateModel(
      id: id,
      name: map['name'] ?? '',
      category: map['category'] ?? 'Needs',
      emoji: map['emoji'] ?? '📦',
    );
  }
}
