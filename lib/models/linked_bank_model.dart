import 'package:cloud_firestore/cloud_firestore.dart';

class LinkedBankModel {
  final String id; // document ID = bankId (e.g. 'gcash', 'bpi', 'unionbank')
  final String bankId;
  final String bankName;
  final String accountNumber;
  final String accountName;
  final String accessToken;
  final DateTime linkedAt;
  final double? lastBalance;
  final DateTime? lastSyncedAt;
  final bool includeInBudget;

  LinkedBankModel({
    required this.id,
    required this.bankId,
    required this.bankName,
    required this.accountNumber,
    required this.accountName,
    required this.accessToken,
    required this.linkedAt,
    this.lastBalance,
    this.lastSyncedAt,
    this.includeInBudget = true,
  });

  factory LinkedBankModel.fromMap(Map<String, dynamic> map, String docId) {
    return LinkedBankModel(
      id: docId,
      bankId: map['bankId'] ?? docId,
      bankName: map['bankName'] ?? 'Unknown',
      accountNumber: map['accountNumber'] ?? '****',
      accountName: map['accountName'] ?? 'Account',
      accessToken: map['accessToken'] ?? '',
      linkedAt: (map['linkedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      lastBalance: (map['lastBalance'] as num?)?.toDouble(),
      lastSyncedAt: (map['lastSyncedAt'] as Timestamp?)?.toDate(),
      includeInBudget: map['includeInBudget'] ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'bankId': bankId,
        'bankName': bankName,
        'accountNumber': accountNumber,
        'accountName': accountName,
        'accessToken': accessToken,
        'linkedAt': Timestamp.fromDate(linkedAt),
        'lastBalance': lastBalance,
        'lastSyncedAt':
            lastSyncedAt != null ? Timestamp.fromDate(lastSyncedAt!) : null,
        'includeInBudget': includeInBudget,
      };
}
