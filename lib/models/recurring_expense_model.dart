import 'package:cloud_firestore/cloud_firestore.dart';

class RecurringExpenseModel {
  final String id;
  final String name;
  final double amount;
  final String walletId;
  final String walletName;
  final String envelopeId;
  final String envelopeName;
  final String frequency; // 'daily', 'weekly', 'bi-weekly', 'monthly'
  final DateTime startDate;
  final DateTime nextExecutionDate;
  final bool isPaused;
  final DateTime createdAt;

  RecurringExpenseModel({
    required this.id,
    required this.name,
    required this.amount,
    required this.walletId,
    required this.walletName,
    required this.envelopeId,
    required this.envelopeName,
    required this.frequency,
    required this.startDate,
    required this.nextExecutionDate,
    this.isPaused = false,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'amount': amount,
      'walletId': walletId,
      'walletName': walletName,
      'envelopeId': envelopeId,
      'envelopeName': envelopeName,
      'frequency': frequency,
      'startDate': Timestamp.fromDate(startDate),
      'nextExecutionDate': Timestamp.fromDate(nextExecutionDate),
      'isPaused': isPaused,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  factory RecurringExpenseModel.fromMap(Map<String, dynamic> map, String docId) {
    return RecurringExpenseModel(
      id: docId,
      name: map['name'] ?? '',
      amount: (map['amount'] ?? 0.0).toDouble(),
      walletId: map['walletId'] ?? '',
      walletName: map['walletName'] ?? '',
      envelopeId: map['envelopeId'] ?? '',
      envelopeName: map['envelopeName'] ?? '',
      frequency: map['frequency'] ?? 'monthly',
      startDate: _parseDateTime(map['startDate']),
      nextExecutionDate: _parseDateTime(map['nextExecutionDate']),
      isPaused: map['isPaused'] ?? false,
      createdAt: _parseDateTime(map['createdAt']),
    );
  }

  /// Valid frequency values for recurring expenses.
  static const validFrequencies = ['daily', 'weekly', 'bi-weekly', 'monthly'];

  /// Validates recurring expense input fields.
  ///
  /// Returns `true` if all fields are valid:
  /// - amount > 0
  /// - walletId is non-empty
  /// - envelopeId is non-empty
  /// - frequency is one of: daily, weekly, bi-weekly, monthly
  /// - name is non-empty
  ///
  /// Returns `false` otherwise.
  static bool validate({
    required String name,
    required double amount,
    required String walletId,
    required String envelopeId,
    required String frequency,
  }) {
    if (amount <= 0) return false;
    if (walletId.isEmpty) return false;
    if (envelopeId.isEmpty) return false;
    if (name.isEmpty) return false;
    if (!validFrequencies.contains(frequency)) return false;
    return true;
  }

  /// Parses a Firestore Timestamp, ISO 8601 string, or null into a DateTime.
  static DateTime _parseDateTime(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    } else if (value is String) {
      return DateTime.parse(value);
    }
    return DateTime.now();
  }
}
