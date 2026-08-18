import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/services/envelope_service.dart';

class AutoCategorySuggestion {
  const AutoCategorySuggestion({
    required this.transactionId,
    required this.description,
    required this.amount,
    required this.date,
    required this.envelope,
  });

  final String transactionId;
  final String description;
  final double amount;
  final DateTime date;
  final EnvelopeModel envelope;

  AutoCategorySuggestion copyWith({EnvelopeModel? envelope}) {
    return AutoCategorySuggestion(
      transactionId: transactionId,
      description: description,
      amount: amount,
      date: date,
      envelope: envelope ?? this.envelope,
    );
  }
}

/// Persists simulator transactions and mirrors confirmed debits into envelopes.
class LinkedBankTransactionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  CollectionReference<Map<String, dynamic>> _transactions(String uid) =>
      _firestore
          .collection('users')
          .doc(uid)
          .collection('linkedBankTransactions');

  Future<Set<String>> _cashWithdrawalTransactionIds(
    String uid,
    String bankId,
  ) async {
    final operations = await _firestore
        .collection('users')
        .doc(uid)
        .collection('linkedBankOperations')
        .where('linkedBankId', isEqualTo: bankId)
        .get();

    return operations.docs
        .map((document) => document.data())
        .where(
          (data) =>
              data['status'] == 'completed' && data['cashWalletId'] is String,
        )
        .map((data) => data['simulatorTransactionId'] as String?)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  String? _recordOnlyReason({
    required String? remoteTransactionId,
    required String? description,
    required Set<String> withdrawalTransactionIds,
  }) {
    if (remoteTransactionId != null &&
        withdrawalTransactionIds.contains(remoteTransactionId)) {
      return 'cashWithdrawal';
    }

    final normalizedDescription = description?.trim().toLowerCase() ?? '';
    // Legacy imports did not retain the operation transaction ID. The simulator
    // emits this exact description exclusively for its cash-withdrawal endpoint.
    if (normalizedDescription == 'cash withdrawal') {
      return 'cashWithdrawal';
    }
    if (normalizedDescription.startsWith('transfer to ') ||
        normalizedDescription.startsWith('transfer from ')) {
      return 'bankTransfer';
    }
    return null;
  }

  Future<void> syncTransactions({
    required String bankId,
    required List<Map<String, dynamic>> transactions,
  }) async {
    final uid = _uid;
    if (uid == null) throw Exception('Not authenticated');

    final collection = _transactions(uid);
    final withdrawalTransactionIds = await _cashWithdrawalTransactionIds(
      uid,
      bankId,
    );
    final batch = _firestore.batch();
    var hasWrites = false;

    for (final transaction in transactions) {
      final id = _stableId(bankId, transaction);
      final reference = collection.doc(id);
      final remoteTransactionId = transaction['id'] as String?;
      final recordOnlyReason = _recordOnlyReason(
        remoteTransactionId: remoteTransactionId,
        description: transaction['description'] as String?,
        withdrawalTransactionIds: withdrawalTransactionIds,
      );
      final isRecordOnly = recordOnlyReason != null;
      final existing = await reference.get();
      if (existing.exists) {
        // Backfill record-only transactions imported before this marker existed.
        if (isRecordOnly && existing.data()?['isRecordOnly'] != true) {
          batch.set(reference, {
            'isRecordOnly': true,
            'recordOnlyReason': recordOnlyReason,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          hasWrites = true;
        }
        continue;
      }

      batch.set(reference, {
        'id': id,
        'remoteTransactionId': remoteTransactionId,
        'linkedBankId': bankId,
        'source': 'simulator',
        'description': transaction['description'] as String? ?? 'Transaction',
        'counterparty': transaction['counterparty'] as String? ?? 'Unknown',
        'amount': (transaction['amount'] as num?)?.toDouble() ?? 0.0,
        'type': transaction['type'] as String? ?? 'debit',
        'currency': transaction['currency'] as String? ?? 'PHP',
        'date': Timestamp.fromDate(_parseDate(transaction['date'])),
        if (isRecordOnly) 'isRecordOnly': true,
        if (isRecordOnly) 'recordOnlyReason': recordOnlyReason,
        'createdAt': FieldValue.serverTimestamp(),
      });
      hasWrites = true;
    }

    if (hasWrites) await batch.commit();
  }

  Future<List<Map<String, dynamic>>> getDisplayTransactions({
    required String bankId,
    required List<Map<String, dynamic>> transactions,
  }) async {
    final uid = _uid;
    if (uid == null) return transactions;

    await syncTransactions(bankId: bankId, transactions: transactions);
    final metadataSnapshot = await _transactions(
      uid,
    ).where('linkedBankId', isEqualTo: bankId).get();
    final metadataById = {
      for (final doc in metadataSnapshot.docs) doc.id: doc.data(),
    };

    return transactions.map((transaction) {
      final localId = _stableId(bankId, transaction);
      final metadata = metadataById[localId];
      final isRecordOnly = metadata?['isRecordOnly'] == true;
      return {
        ...transaction,
        'localTransactionId': localId,
        'isRecordOnly': isRecordOnly,
        'isCategorized': metadata?['envTransactionId'] != null,
        'envelopeId': metadata?['envelopeId'],
        'envelopeName': metadata?['envelopeName'],
      };
    }).toList();
  }

  Future<List<Map<String, dynamic>>> getCachedDisplayTransactions(
    String bankId,
  ) async {
    final uid = _uid;
    if (uid == null) return [];

    final withdrawalTransactionIds = await _cashWithdrawalTransactionIds(
      uid,
      bankId,
    );
    final snapshot = await _transactions(
      uid,
    ).where('linkedBankId', isEqualTo: bankId).get();
    final cachedTransactions = snapshot.docs.map((doc) {
      final data = doc.data();
      final localId = data['id'] as String? ?? doc.id;
      final remoteId =
          data['remoteTransactionId'] as String? ??
          localId.replaceFirst('${bankId}_', '');
      final recordOnlyReason = _recordOnlyReason(
        remoteTransactionId: remoteId,
        description: data['description'] as String?,
        withdrawalTransactionIds: withdrawalTransactionIds,
      );
      final isRecordOnly =
          data['isRecordOnly'] == true || recordOnlyReason != null;
      final date = data['date'];
      return <String, dynamic>{
        'id': remoteId,
        'description': data['description'],
        'counterparty': data['counterparty'],
        'amount': data['amount'],
        'type': data['type'],
        'currency': data['currency'],
        'date': date is Timestamp ? date.toDate().toIso8601String() : date,
        'localTransactionId': localId,
        'isRecordOnly': isRecordOnly,
        'isCategorized': data['envTransactionId'] != null,
        'envelopeId': data['envelopeId'],
        'envelopeName': data['envelopeName'],
      };
    }).toList();
    cachedTransactions.sort((a, b) {
      final aDate =
          DateTime.tryParse(a['date'] as String? ?? '') ?? DateTime(0);
      final bDate =
          DateTime.tryParse(b['date'] as String? ?? '') ?? DateTime(0);
      return bDate.compareTo(aDate);
    });
    return cachedTransactions;
  }

  /// Returns non-mutating envelope matches for uncategorized bank debits.
  Future<List<AutoCategorySuggestion>> getAutoCategorySuggestions(
    String bankId,
  ) async {
    final uid = _uid;
    if (uid == null) throw Exception('Not authenticated');

    final envelopeSnapshot = await _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .get();
    final envelopes = envelopeSnapshot.docs
        .map((doc) => EnvelopeModel.fromMap({...doc.data(), 'id': doc.id}))
        .where((envelope) => envelope.type == 'spending')
        .toList();

    final transactionSnapshot = await _transactions(
      uid,
    ).where('linkedBankId', isEqualTo: bankId).get();
    final suggestions = <AutoCategorySuggestion>[];
    for (final document in transactionSnapshot.docs) {
      final data = document.data();
      if (data['isRecordOnly'] == true ||
          data['type'] != 'debit' ||
          data['envTransactionId'] != null) {
        continue;
      }

      final envelope = _findMatchingEnvelope(
        envelopes,
        data['description'] as String? ?? '',
      );
      if (envelope == null) continue;

      final rawDate = data['date'];
      suggestions.add(
        AutoCategorySuggestion(
          transactionId: document.id,
          description: data['description'] as String? ?? 'Transaction',
          amount: (data['amount'] as num?)?.toDouble() ?? 0,
          date: rawDate is Timestamp ? rawDate.toDate() : _parseDate(rawDate),
          envelope: envelope,
        ),
      );
    }
    suggestions.sort((first, second) => second.date.compareTo(first.date));
    return suggestions;
  }

  /// Applies only suggestions the user explicitly confirmed in the review UI.
  Future<int> applyAutoCategorySuggestions(
    List<AutoCategorySuggestion> suggestions,
  ) async {
    final uid = _uid;
    if (uid == null) throw Exception('Not authenticated');

    var appliedCount = 0;
    for (final suggestion in suggestions) {
      final transactionRef = _transactions(uid).doc(suggestion.transactionId);
      final transactionSnapshot = await transactionRef.get();
      if (!transactionSnapshot.exists) continue;

      final data = transactionSnapshot.data()!;
      if (data['isRecordOnly'] == true ||
          data['type'] != 'debit' ||
          data['envTransactionId'] != null) {
        continue;
      }
      await _assignToEnvelope(
        transactionRef: transactionRef,
        data: data,
        envelope: suggestion.envelope,
      );
      appliedCount++;
    }
    return appliedCount;
  }

  Future<void> assignTransactionToEnvelope({
    required String bankId,
    required Map<String, dynamic> transaction,
    required EnvelopeModel envelope,
    required EnvelopeService envelopeService,
  }) async {
    final uid = _uid;
    if (uid == null) throw Exception('Not authenticated');

    await syncTransactions(bankId: bankId, transactions: [transaction]);
    final transactionRef = _transactions(
      uid,
    ).doc(_stableId(bankId, transaction));
    final snapshot = await transactionRef.get();
    if (!snapshot.exists) throw Exception('Bank transaction not found.');

    final data = snapshot.data()!;
    if (data['isRecordOnly'] == true) {
      throw ArgumentError('Cash withdrawals are record-only transactions.');
    }
    if (data['type'] != 'debit') {
      throw ArgumentError(
        'Only debit transactions can be assigned to envelopes.',
      );
    }
    if (data['envelopeId'] == envelope.id) return;

    await _removeCategorization(
      transactionRef: transactionRef,
      data: data,
      envelopeService: envelopeService,
    );
    await _assignToEnvelope(
      transactionRef: transactionRef,
      data: data,
      envelope: envelope,
    );
  }

  Future<void> uncategorizeTransaction({
    required String bankId,
    required Map<String, dynamic> transaction,
    required EnvelopeService envelopeService,
  }) async {
    final uid = _uid;
    if (uid == null) throw Exception('Not authenticated');

    final transactionRef = _transactions(
      uid,
    ).doc(_stableId(bankId, transaction));
    final snapshot = await transactionRef.get();
    if (!snapshot.exists) return;

    await _removeCategorization(
      transactionRef: transactionRef,
      data: snapshot.data()!,
      envelopeService: envelopeService,
    );
  }

  /// Turns the budget effect of existing simulator categorizations on or off
  /// without removing their envelope history or bank category assignment.
  ///
  /// A disabled category remains visible in its envelope as a reference-only
  /// transaction. Re-enabling the bank restores its original budget impact.
  Future<int> setCategorizedTransactionsBudgetImpact({
    required String bankId,
    required bool enabled,
  }) async {
    final uid = _uid;
    if (uid == null) throw Exception('Not authenticated');

    final snapshot = await _transactions(
      uid,
    ).where('linkedBankId', isEqualTo: bankId).get();
    final affectedEnvelopeIds = <String>{};
    var changedCount = 0;

    for (final document in snapshot.docs) {
      if (document.data()['isRecordOnly'] == true) continue;
      final changed = await _setCategorizationBudgetImpact(
        transactionRef: document.reference,
        enabled: enabled,
      );
      if (changed) {
        changedCount++;
        final envelopeId = document.data()['envelopeId'] as String?;
        if (envelopeId != null && envelopeId.isNotEmpty) {
          affectedEnvelopeIds.add(envelopeId);
        }
      }
    }

    // Previous versions clamped reversed deductions to zero. Reconcile only
    // the current budget cycle after a toggle to repair any balance drift that
    // clamp caused while still preserving reference-only bank transactions.
    for (final envelopeId in affectedEnvelopeIds) {
      await _reconcileCurrentCycleRemainingAmount(envelopeId);
    }

    return changedCount;
  }

  Future<bool> _setCategorizationBudgetImpact({
    required DocumentReference<Map<String, dynamic>> transactionRef,
    required bool enabled,
  }) async {
    final uid = _uid;
    if (uid == null) throw Exception('Not authenticated');

    return _firestore.runTransaction((transaction) async {
      // Read every document before making a write.
      final bankTransactionSnapshot = await transaction.get(transactionRef);
      if (!bankTransactionSnapshot.exists) return false;

      final bankTransaction = bankTransactionSnapshot.data()!;
      final envelopeId = bankTransaction['envelopeId'] as String?;
      final envelopeTransactionId =
          bankTransaction['envTransactionId'] as String?;
      if (envelopeId == null || envelopeTransactionId == null) return false;

      final isCurrentlyBudgeted =
          bankTransaction['budgetImpactActive'] != false;
      if (isCurrentlyBudgeted == enabled) return false;

      final envelopeRef = _firestore
          .collection('users')
          .doc(uid)
          .collection('envelopes')
          .doc(envelopeId);
      final envelopeTransactionRef = _firestore
          .collection('users')
          .doc(uid)
          .collection('transactions')
          .doc(envelopeTransactionId);

      final envelopeSnapshot = await transaction.get(envelopeRef);
      final envelopeTransactionSnapshot = await transaction.get(
        envelopeTransactionRef,
      );
      if (!envelopeSnapshot.exists || !envelopeTransactionSnapshot.exists) {
        return false;
      }

      final remaining =
          (envelopeSnapshot.data()?['remainingAmount'] as num?)?.toDouble() ??
          0.0;
      final amount =
          (envelopeTransactionSnapshot.data()?['amount'] as num?)?.toDouble() ??
          0.0;
      final updatedRemaining = enabled
          ? remaining - amount
          : remaining + amount;

      transaction.update(envelopeRef, {'remainingAmount': updatedRemaining});
      transaction.update(envelopeTransactionRef, {
        'budgetImpactActive': enabled,
      });
      transaction.update(transactionRef, {'budgetImpactActive': enabled});
      return true;
    });
  }

  /// Restores the balance for the current envelope period from active expense
  /// records. Linked-bank records marked reference-only are deliberately
  /// excluded while Include in Budget is off.
  Future<void> _reconcileCurrentCycleRemainingAmount(String envelopeId) async {
    final uid = _uid;
    if (uid == null) throw Exception('Not authenticated');

    final userDoc = _firestore.collection('users').doc(uid);
    final envelopeRef = userDoc.collection('envelopes').doc(envelopeId);
    final envelopeSnapshot = await envelopeRef.get();
    if (!envelopeSnapshot.exists) return;

    final envelopeData = envelopeSnapshot.data()!;
    final periodStart =
        _asDateTime(envelopeData['lastRolloverAt']) ??
        _asDateTime(envelopeData['createdAt']);
    final transactionsSnapshot = await userDoc
        .collection('transactions')
        .where('envelopeId', isEqualTo: envelopeId)
        .get();

    var activeSpent = 0.0;
    for (final transaction in transactionsSnapshot.docs) {
      final data = transaction.data();
      if (data['budgetImpactActive'] == false) continue;

      final transactionDate = _asDateTime(data['timestamp']);
      if (periodStart != null &&
          transactionDate != null &&
          transactionDate.isBefore(periodStart)) {
        continue;
      }
      activeSpent += (data['amount'] as num?)?.toDouble() ?? 0.0;
    }

    await _firestore.runTransaction((transaction) async {
      final currentEnvelope = await transaction.get(envelopeRef);
      if (!currentEnvelope.exists) return;

      final budgetAmount =
          (currentEnvelope.data()?['budgetAmount'] as num?)?.toDouble() ?? 0.0;
      transaction.update(envelopeRef, {
        'remainingAmount': budgetAmount - activeSpent,
      });
    });
  }

  DateTime? _asDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Future<void> _removeCategorization({
    required DocumentReference<Map<String, dynamic>> transactionRef,
    required Map<String, dynamic> data,
    required EnvelopeService envelopeService,
  }) async {
    final envelopeId = data['envelopeId'] as String?;
    final envTransactionId = data['envTransactionId'] as String?;
    if (envelopeId == null || envTransactionId == null) return;

    await envelopeService.deleteTransaction(
      transactionId: envTransactionId,
      envelopeId: envelopeId,
      amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
    );
    await transactionRef.update({
      'envelopeId': FieldValue.delete(),
      'envelopeName': FieldValue.delete(),
      'envTransactionId': FieldValue.delete(),
      'budgetImpactActive': FieldValue.delete(),
    });
  }

  Future<void> _assignToEnvelope({
    required DocumentReference<Map<String, dynamic>> transactionRef,
    required Map<String, dynamic> data,
    required EnvelopeModel envelope,
  }) async {
    if (data['isRecordOnly'] == true) {
      throw ArgumentError('Cash withdrawals are record-only transactions.');
    }

    final uid = _uid;
    if (uid == null) throw Exception('Not authenticated');

    final envelopeTransactionRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('transactions')
        .doc();
    final envelopeRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .doc(envelope.id);
    final amount = (data['amount'] as num?)?.toDouble() ?? 0.0;

    await _firestore.runTransaction((transaction) async {
      final envelopeSnapshot = await transaction.get(envelopeRef);
      if (!envelopeSnapshot.exists) throw Exception('Envelope not found.');
      final remaining =
          (envelopeSnapshot.data()?['remainingAmount'] as num?)?.toDouble() ??
          0.0;

      transaction.update(envelopeRef, {'remainingAmount': remaining - amount});
      transaction.set(envelopeTransactionRef, {
        'id': envelopeTransactionRef.id,
        'envelopeId': envelope.id,
        'amount': amount,
        'productName': data['description'] as String? ?? 'Transaction',
        'walletId': null,
        'source': 'bank',
        'importSource': 'simulator',
        'linkedBankId': data['linkedBankId'],
        'linkedBankTransactionId': data['id'],
        'budgetImpactActive': true,
        'timestamp': FieldValue.serverTimestamp(),
      });
      transaction.update(transactionRef, {
        'envelopeId': envelope.id,
        'envelopeName': envelope.name,
        'envTransactionId': envelopeTransactionRef.id,
        'budgetImpactActive': true,
      });
    });
  }

  String _stableId(String bankId, Map<String, dynamic> transaction) {
    final apiId = (transaction['id'] as String? ?? '').trim();
    if (apiId.isNotEmpty) return '${bankId}_$apiId';

    final raw = [
      bankId,
      transaction['date'] ?? '',
      transaction['description'] ?? '',
      transaction['amount'] ?? '',
    ].join('|');
    return '${bankId}_${base64Url.encode(utf8.encode(raw)).replaceAll('=', '')}';
  }

  DateTime _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }

  EnvelopeModel? _findMatchingEnvelope(
    List<EnvelopeModel> envelopes,
    String description,
  ) {
    final extractedCategory = _extractCategory(description);
    if (extractedCategory != null) {
      for (final envelope in envelopes) {
        if (envelope.category.toLowerCase() == extractedCategory) {
          return envelope;
        }
      }
    }

    final normalizedDescription = _normalize(description);
    for (final envelope in envelopes) {
      final keywords = _keywordsForCategory(_normalize(envelope.category));
      if (keywords.any(normalizedDescription.contains)) return envelope;
    }
    return null;
  }

  List<String> _keywordsForCategory(String category) {
    if (category.contains('food') || category.contains('grocery')) {
      return [
        'food',
        'grocery',
        'restaurant',
        'jollibee',
        'mcdonald',
        'kfc',
        'chowking',
        'mang inasal',
        'starbucks',
        'coffee',
        'cafe',
        'grab food',
        'foodpanda',
      ];
    }
    if (category.contains('transport')) {
      return [
        'transport',
        'grabcar',
        'grab car',
        'taxi',
        'angkas',
        'joyride',
        'ride',
        'fuel',
        'gasoline',
        'petron',
        'shell',
        'caltex',
        'parking',
        'toll',
        'mrt',
        'lrt',
        'bus',
      ];
    }
    if (category.contains('phone') || category.contains('mobile')) {
      return [
        'mobile',
        'phone',
        'prepaid',
        'postpaid',
        'mobile load',
        'data load',
        'globe',
        'smart',
        'dito',
        'telecom',
      ];
    }
    if (category.contains('shop')) {
      return [
        'shopping',
        'shopee',
        'lazada',
        'amazon',
        'department store',
        'uniqlo',
        'zara',
        'h&m',
      ];
    }
    if (category.contains('fun') || category.contains('entertainment')) {
      return [
        'cinema',
        'movie',
        'netflix',
        'spotify',
        'steam',
        'game',
        'playstation',
        'concert',
        'karaoke',
      ];
    }
    if (category.contains('health') || category.contains('medication')) {
      return [
        'health',
        'medicine',
        'medication',
        'pharmacy',
        'mercury drug',
        'watsons',
        'clinic',
        'hospital',
        'doctor',
        'dentist',
        'vitamin',
      ];
    }
    if (category.contains('fee')) {
      return [
        'fee',
        'charge',
        'service charge',
        'convenience fee',
        'transfer fee',
        'commission',
        'penalty',
        'interest',
        'atm fee',
      ];
    }

    // "Other" deliberately has no catch-all keywords. Transactions without a
    // confident category match remain uncategorized for the user to review.
    return [category];
  }

  String _normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ');

  String? _extractCategory(String description) {
    if (description.contains('·')) {
      return description.split('·').last.trim().toLowerCase();
    }
    if (description.contains(' - ')) {
      return description.split(' - ').first.trim().toLowerCase();
    }
    final category = description.trim().toLowerCase();
    return category.isEmpty ? null : category;
  }
}

final linkedBankTransactionServiceProvider = Provider(
  (ref) => LinkedBankTransactionService(),
);
