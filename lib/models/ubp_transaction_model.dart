import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a UnionBank transaction stored in Firestore.
/// These are either synced from the UBP API or created locally from transfers.
class UbpTransactionModel {
  final String id;
  final String description;
  final double amount;
  final String type; // 'debit' | 'credit'
  final String currency;
  final DateTime date;

  /// If non-null, this transaction has been categorized to an envelope.
  final String? envelopeId;

  /// Display name of the assigned envelope (denormalized for easy display).
  final String? envelopeName;

  /// Source of this transaction record.
  final String source; // 'api' | 'transfer'

  UbpTransactionModel({
    required this.id,
    required this.description,
    required this.amount,
    required this.type,
    required this.currency,
    required this.date,
    this.envelopeId,
    this.envelopeName,
    this.source = 'api',
  });

  bool get isCategorized => envelopeId != null && envelopeId!.isNotEmpty;
  bool get isDebit => type == 'debit';

  Map<String, dynamic> toMap() => {
        'id': id,
        'description': description,
        'amount': amount,
        'type': type,
        'currency': currency,
        'date': Timestamp.fromDate(date),
        'envelopeId': envelopeId,
        'envelopeName': envelopeName,
        'source': source,
        'createdAt': FieldValue.serverTimestamp(),
      };

  factory UbpTransactionModel.fromMap(Map<String, dynamic> map) {
    DateTime parseDate(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is String && raw.isNotEmpty) {
        return DateTime.tryParse(raw) ?? DateTime.now();
      }
      return DateTime.now();
    }

    return UbpTransactionModel(
      id: map['id'] as String? ?? '',
      description: map['description'] as String? ?? 'Transaction',
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      type: map['type'] as String? ?? 'debit',
      currency: map['currency'] as String? ?? 'PHP',
      date: parseDate(map['date']),
      envelopeId: map['envelopeId'] as String?,
      envelopeName: map['envelopeName'] as String?,
      source: map['source'] as String? ?? 'api',
    );
  }

  UbpTransactionModel copyWith({
    String? envelopeId,
    String? envelopeName,
  }) =>
      UbpTransactionModel(
        id: id,
        description: description,
        amount: amount,
        type: type,
        currency: currency,
        date: date,
        envelopeId: envelopeId ?? this.envelopeId,
        envelopeName: envelopeName ?? this.envelopeName,
        source: source,
      );
}
