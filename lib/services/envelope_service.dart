import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/ready_to_assign_calculator.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/services/activity_log_service.dart';
import '../models/envelope_model.dart';

class EnvelopeService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String uid;

  EnvelopeService(this.uid);

  /// Uses the same balance inputs as [unallocatedBalanceProvider].
  Future<double> _getReadyToAssignBalance() async {
    final userDoc = _firestore.collection('users').doc(uid);
    final walletsSnap = await userDoc.collection('wallets').get();
    final envelopesSnap = await userDoc.collection('envelopes').get();
    final linkedBanksSnap = await userDoc.collection('linkedBanks').get();

    final walletBalance = walletsSnap.docs
        .where((doc) {
          final data = doc.data();
          final isDebit = (data['accountClassification'] ?? 'debit') == 'debit';
          final includeInBudget = data['includeInBudget'] ?? true;
          return isDebit && includeInBudget;
        })
        .fold(
          0.0,
          (total, doc) =>
              total + ((doc.data()['balance'] ?? 0.0) as num).toDouble(),
        );
    final linkedBankBalance = linkedBanksSnap.docs
        .where((doc) => doc.data()['includeInBudget'] ?? true)
        .fold(
          0.0,
          (total, doc) =>
              total + ((doc.data()['lastBalance'] ?? 0.0) as num).toDouble(),
        );

    return calculateReadyToAssign(
      walletBalance: walletBalance,
      linkedBankBalance: linkedBankBalance,
      envelopeRemainingAmounts: envelopesSnap.docs.map(
        (doc) => ((doc.data()['remainingAmount'] ?? 0.0) as num).toDouble(),
      ),
    );
  }

  /// Streams one envelope document so detail views receive every balance and
  /// budget mutation without depending on a collection-level cached value.
  Stream<EnvelopeModel?> watchEnvelope(String envelopeId) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .doc(envelopeId)
        .snapshots()
        .map((snapshot) {
          final data = snapshot.data();
          if (!snapshot.exists || data == null) return null;
          return EnvelopeModel.fromMap({...data, 'id': snapshot.id});
        });
  }

  Stream<List<EnvelopeModel>> getEnvelopes() {
    debugPrint("DEBUG: Fetching envelopes for UID: $uid");

    return _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .snapshots()
        .map((snapshot) {
          debugPrint(
            "DEBUG: Documents found in Firestore: ${snapshot.docs.length}",
          );

          return snapshot.docs.map((doc) {
            debugPrint("DEBUG: Doc Data: ${doc.data()}");
            final data = doc.data();
            if ((data['id'] as String? ?? '').isEmpty) {
              data['id'] = doc.id;
            }
            return EnvelopeModel.fromMap(data);
          }).toList();
        });
  }

  /// Applies due period rollovers without creating or moving money.
  ///
  /// A carried amount becomes both the new period's budget and its starting
  /// balance. For example, ₱10,000 budget with ₱3,000 remaining becomes
  /// ₱3,000 budget and ₱3,000 remaining until the user funds it again.
  Future<void> processDueRollovers({DateTime? now}) async {
    final rolloverAt = now ?? DateTime.now();
    final envelopesRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes');
    final snapshot = await envelopesRef.get();

    for (final envelope in snapshot.docs) {
      await _firestore.runTransaction((transaction) async {
        final current = await transaction.get(envelope.reference);
        if (!current.exists) return;

        final data = current.data()!;
        final budgetAmount = ((data['budgetAmount'] ?? 0.0) as num).toDouble();
        final remainingAmount = ((data['remainingAmount'] ?? 0.0) as num)
            .toDouble();
        final previousRolloverAmount = (data['lastRolloverAmount'] as num?)
            ?.toDouble();

        // Repair the exact shape written by the retired scheduled formula:
        // remaining = budget + previous rollover. This preserves a real
        // carried balance while eliminating the duplicated budget amount.
        final isLegacyRolloverMismatch =
            data['lastResetAt'] != null &&
            previousRolloverAmount != null &&
            (remainingAmount - (budgetAmount + previousRolloverAmount)).abs() <
                0.001;
        if (isLegacyRolloverMismatch) {
          transaction.update(envelope.reference, {
            'budgetAmount': previousRolloverAmount,
            'remainingAmount': previousRolloverAmount,
            'lastRolloverAmount': FieldValue.delete(),
            'lastRolloverAt': data['lastResetAt'],
            'lastResetAt': FieldValue.delete(),
          });
          return;
        }

        final lastRolloverAt =
            _asDateTime(data['lastRolloverAt']) ??
            _asDateTime(data['createdAt']);
        if (lastRolloverAt == null) {
          // Existing envelopes did not persist a reset date. Establish a
          // baseline without retroactively changing their current budget.
          transaction.update(envelope.reference, {
            'lastRolloverAt': Timestamp.fromDate(rolloverAt),
          });
          return;
        }
        if (!_isRolloverDue(lastRolloverAt, rolloverAt, data['resetPeriod'])) {
          return;
        }

        // The amount left at the end of a period becomes both the next
        // period's limit and its starting balance.
        transaction.update(envelope.reference, {
          'budgetAmount': remainingAmount,
          'remainingAmount': remainingAmount,
          'lastRolloverAmount': FieldValue.delete(),
          'lastRolloverAt': Timestamp.fromDate(rolloverAt),
          'lastResetAt': FieldValue.delete(),
        });
      });
    }
  }

  DateTime? _asDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  bool _isRolloverDue(DateTime lastRolloverAt, DateTime now, dynamic period) {
    final lastDate = DateTime(
      lastRolloverAt.year,
      lastRolloverAt.month,
      lastRolloverAt.day,
    );
    final currentDate = DateTime(now.year, now.month, now.day);
    if (!currentDate.isAfter(lastDate)) return false;

    switch (period as String? ?? 'monthly') {
      case 'daily':
        return currentDate.difference(lastDate).inDays >= 1;
      case 'weekly':
        return currentDate.difference(lastDate).inDays >= 7;
      case 'bi-weekly':
        return currentDate.difference(lastDate).inDays >= 14;
      case 'monthly':
        return (currentDate.year * 12 + currentDate.month) -
                (lastDate.year * 12 + lastDate.month) >=
            1;
      default:
        return false;
    }
  }

  Future<void> addEnvelope({
    required String name,
    required double amount,
    required String type,
    required String category,
    String classification = 'needs',
    String resetPeriod = 'monthly',
    DateTime? dueDate,
    String? fundFromWalletId,
  }) async {
    final docRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .doc();

    if (fundFromWalletId != null && amount > 0) {
      // Atomically create envelope and deduct from wallet
      final walletRef = _firestore
          .collection('users')
          .doc(uid)
          .collection('wallets')
          .doc(fundFromWalletId);
      final walletTxRef = walletRef.collection('transactions').doc();

      await _firestore.runTransaction((transaction) async {
        final walletSnap = await transaction.get(walletRef);
        if (!walletSnap.exists) {
          throw Exception('Wallet not found.');
        }

        final walletBalance = (walletSnap.data()?['balance'] ?? 0.0).toDouble();
        if (amount > walletBalance) {
          throw ArgumentError('Allocation amount exceeds the wallet balance.');
        }

        // Deduct from wallet
        transaction.update(walletRef, {'balance': walletBalance - amount});

        // Record wallet transaction
        transaction.set(walletTxRef, {
          'type': 'expense',
          'amount': amount,
          'description': 'Budget: $name',
          'date': Timestamp.fromDate(DateTime.now()),
          'createdAt': FieldValue.serverTimestamp(),
        });

        // Create envelope
        transaction.set(docRef, {
          'id': docRef.id,
          'name': name,
          'budgetAmount': amount,
          'remainingAmount': amount,
          'type': type,
          'category': category,
          'classification': classification,
          'resetPeriod': resetPeriod,
          'fundedFromWalletId': fundFromWalletId,
          'dueDate': dueDate?.toIso8601String(),
          'createdAt': FieldValue.serverTimestamp(),
        });
      });
    } else {
      await docRef.set({
        'id': docRef.id,
        'name': name,
        'budgetAmount': amount,
        'remainingAmount': amount,
        'type': type,
        'category': category,
        'classification': classification,
        'resetPeriod': resetPeriod,
        'fundedFromWalletId': null,
        'dueDate': dueDate?.toIso8601String(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    await ActivityLogService.log(
      type: ActivityType.envelopeCreated,
      description: 'Created envelope "$name" ($category, resets $resetPeriod)',
      metadata: {'envelopeId': docRef.id, 'amount': amount},
    );
  }

  /// Creates an envelope funded from the "Ready to Assign" pool.
  ///
  /// Unlike [addEnvelope], this does NOT deduct from any specific wallet.
  /// The budget is allocated from the computed unallocated balance
  /// (sum of included wallet balances minus all existing allocations).
  ///
  /// Validates server-side that the requested amount does not exceed the
  /// available Ready to Assign balance to prevent over-allocation.
  Future<void> addEnvelopeFromReadyToAssign({
    required String name,
    required double amount,
    required String type,
    required String category,
    String classification = 'needs',
    String resetPeriod = 'monthly',
    DateTime? dueDate,
    bool isRecurringBill = false,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('Budget amount must be greater than zero.');
    }
    if (isRecurringBill && dueDate == null) {
      throw ArgumentError('A recurring bill requires a due date.');
    }

    // Server-side validation uses the same formula as the Ready to Assign UI.
    final available = await _getReadyToAssignBalance();

    if (amount > available) {
      throw ArgumentError(
        'Insufficient Ready to Assign balance. Available: ₱${available.toStringAsFixed(2)}',
      );
    }

    final userDoc = _firestore.collection('users').doc(uid);
    final docRef = userDoc.collection('envelopes').doc();
    final recurrenceMetadata = isRecurringBill
        ? {
            'isRecurringTemplate': true,
            'recurrenceActive': true,
            'recurrenceSeriesId': docRef.id,
            'recurrenceDay': dueDate!.day,
            'recurringAmount': amount,
            'lastRecurringOccurrenceMonth':
                '${dueDate.year}-${dueDate.month.toString().padLeft(2, '0')}',
          }
        : <String, dynamic>{};

    await docRef.set({
      'id': docRef.id,
      'name': name,
      'budgetAmount': amount,
      'remainingAmount': amount,
      'type': type,
      'category': category,
      'classification': classification,
      'resetPeriod': resetPeriod,
      'fundedFromWalletId': null,
      'dueDate': dueDate?.toIso8601String(),
      'createdAt': FieldValue.serverTimestamp(),
      ...recurrenceMetadata,
    });

    await ActivityLogService.log(
      type: ActivityType.envelopeCreated,
      description:
          'Created envelope "$name" ($category, resets $resetPeriod) from Ready to Assign',
      metadata: {'envelopeId': docRef.id, 'amount': amount},
    );
  }

  /// Funds an existing envelope from the "Ready to Assign" pool.
  ///
  /// Unlike [fundEnvelopeFromWallet], this does NOT deduct from any specific
  /// wallet. The allocation reduces the computed unallocated balance automatically
  /// since the envelope's budgetAmount is subtracted in the balance calculation.
  ///
  /// Validates server-side that the requested amount does not exceed the
  /// available Ready to Assign balance.
  Future<void> fundEnvelopeFromReadyToAssign({
    required String envelopeId,
    required double amount,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('Amount must be greater than zero.');
    }

    // Server-side validation uses the same formula as the Ready to Assign UI.
    final available = await _getReadyToAssignBalance();

    if (amount > available) {
      throw ArgumentError(
        'Insufficient Ready to Assign balance. Available: ₱${available.toStringAsFixed(2)}',
      );
    }

    final userDoc = _firestore.collection('users').doc(uid);
    final envelopeRef = userDoc.collection('envelopes').doc(envelopeId);

    await _firestore.runTransaction((transaction) async {
      final envelopeSnap = await transaction.get(envelopeRef);
      if (!envelopeSnap.exists) throw Exception('Envelope not found.');

      final currentBudget = (envelopeSnap.data()?['budgetAmount'] ?? 0.0)
          .toDouble();
      final currentRemaining = (envelopeSnap.data()?['remainingAmount'] ?? 0.0)
          .toDouble();

      transaction.update(envelopeRef, {
        'budgetAmount': currentBudget + amount,
        'remainingAmount': currentRemaining + amount,
      });
    });

    await ActivityLogService.log(
      type: ActivityType.budgetAdjusted,
      description:
          'Funded envelope with ${formatPeso(amount)} from Ready to Assign',
      metadata: {
        'envelopeId': envelopeId,
        'amount': amount,
        'source': 'readyToAssign',
      },
    );
  }

  /// Funds an existing envelope by allocating money from a wallet.
  ///
  /// Atomically deducts [amount] from the wallet and adds it to both
  /// the envelope's [budgetAmount] and [remainingAmount].
  Future<void> fundEnvelopeFromWallet({
    required String envelopeId,
    required String walletId,
    required double amount,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('Amount must be greater than zero.');
    }

    final walletRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('wallets')
        .doc(walletId);
    final envelopeRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .doc(envelopeId);
    final walletTxRef = walletRef.collection('transactions').doc();

    String envelopeName = '';

    await _firestore.runTransaction((transaction) async {
      final walletSnap = await transaction.get(walletRef);
      final envelopeSnap = await transaction.get(envelopeRef);

      if (!walletSnap.exists) throw Exception('Wallet not found.');
      if (!envelopeSnap.exists) throw Exception('Envelope not found.');

      final walletBalance = (walletSnap.data()?['balance'] ?? 0.0).toDouble();
      if (amount > walletBalance) {
        throw ArgumentError('Allocation amount exceeds the wallet balance.');
      }

      final currentBudget = (envelopeSnap.data()?['budgetAmount'] ?? 0.0)
          .toDouble();
      final currentRemaining = (envelopeSnap.data()?['remainingAmount'] ?? 0.0)
          .toDouble();
      envelopeName = envelopeSnap.data()?['name'] ?? 'Budget';

      // Deduct from wallet
      transaction.update(walletRef, {'balance': walletBalance - amount});

      // Record wallet transaction
      transaction.set(walletTxRef, {
        'type': 'expense',
        'amount': amount,
        'description': 'Budget: $envelopeName',
        'date': Timestamp.fromDate(DateTime.now()),
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Add to envelope and track the funding wallet
      transaction.update(envelopeRef, {
        'budgetAmount': currentBudget + amount,
        'remainingAmount': currentRemaining + amount,
        'fundedFromWalletId': walletId,
      });
    });

    await ActivityLogService.log(
      type: ActivityType.budgetAdjusted,
      description: 'Funded envelope with ${formatPeso(amount)} from wallet',
      metadata: {
        'envelopeId': envelopeId,
        'walletId': walletId,
        'amount': amount,
      },
    );
  }

  Future<void> transferBetweenEnvelopes({
    required EnvelopeModel from,
    required EnvelopeModel to,
    required double amount,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('Transfer amount must be greater than zero.');
    }
    if (amount > from.remainingAmount) {
      throw ArgumentError(
        'Insufficient balance. "${from.name}" only has ${formatPeso(from.remainingAmount)} remaining.',
      );
    }

    final fromRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .doc(from.id);
    final toRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .doc(to.id);

    await _firestore.runTransaction((tx) async {
      tx.update(fromRef, {
        'budgetAmount': from.budgetAmount - amount,
        'remainingAmount': from.remainingAmount - amount,
      });
      tx.update(toRef, {
        'budgetAmount': to.budgetAmount + amount,
        'remainingAmount': to.remainingAmount + amount,
      });
    });

    await ActivityLogService.log(
      type: ActivityType.budgetAdjusted,
      description:
          'Transferred ${formatPeso(amount)} from "${from.name}" to "${to.name}"',
      metadata: {
        'fromEnvelopeId': from.id,
        'toEnvelopeId': to.id,
        'amount': amount,
      },
    );
  }

  Future<void> updateEnvelopeBudget({
    required String id,
    required double newBudget,
    required double newRemaining,
  }) async {
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .doc(id)
        .update({'budgetAmount': newBudget, 'remainingAmount': newRemaining});
  }

  /// Records a bill payment and its wallet deduction as one reversible operation.
  Future<void> recordBillPayment({
    required String envelopeId,
    required String walletId,
    required double amount,
    required String description,
    required DateTime date,
  }) async {
    if (amount <= 0 || amount > 9999999.99) {
      throw ArgumentError(
        'Bill payment must be between ₱0.01 and ₱9,999,999.99.',
      );
    }

    final userDoc = _firestore.collection('users').doc(uid);
    final envelopeRef = userDoc.collection('envelopes').doc(envelopeId);
    final walletRef = userDoc.collection('wallets').doc(walletId);
    final rootTransactionRef = userDoc.collection('transactions').doc();
    final walletTransactionRef = walletRef.collection('transactions').doc();

    await _firestore.runTransaction((transaction) async {
      final envelopeSnapshot = await transaction.get(envelopeRef);
      final walletSnapshot = await transaction.get(walletRef);
      if (!envelopeSnapshot.exists) throw Exception('Bill envelope not found.');
      if (!walletSnapshot.exists) throw Exception('Wallet not found.');

      final envelopeData = envelopeSnapshot.data()!;
      if ((envelopeData['type'] ?? 'spending') != 'bill') {
        throw ArgumentError(
          'Only bill envelopes can be paid from this screen.',
        );
      }

      final previousBudget = ((envelopeData['budgetAmount'] ?? 0.0) as num)
          .toDouble();
      final previousRemaining =
          ((envelopeData['remainingAmount'] ?? 0.0) as num).toDouble();
      final walletBalance = ((walletSnapshot.data()?['balance'] ?? 0.0) as num)
          .toDouble();

      if (amount > previousBudget) {
        throw ArgumentError('Payment amount exceeds the bill budget.');
      }
      if (amount > walletBalance) {
        throw ArgumentError('Payment amount exceeds the wallet balance.');
      }

      transaction.update(walletRef, {'balance': walletBalance - amount});
      transaction.update(envelopeRef, {
        'budgetAmount': amount,
        'remainingAmount': 0.0,
        'paidFromWalletId': walletId,
        'paidWalletTransactionId': walletTransactionRef.id,
        'paidAt': date.toIso8601String(),
      });
      transaction.set(rootTransactionRef, {
        'id': rootTransactionRef.id,
        'envelopeId': envelopeId,
        'walletId': walletId,
        'walletTransactionId': walletTransactionRef.id,
        'amount': amount,
        'productName': description,
        'type': 'bill_payment',
        'timestamp': Timestamp.fromDate(date),
      });
      transaction.set(walletTransactionRef, {
        'type': 'expense',
        'operationType': 'billPayment',
        'envelopeId': envelopeId,
        'rootTransactionId': rootTransactionRef.id,
        'previousBudgetAmount': previousBudget,
        'previousRemainingAmount': previousRemaining,
        'amount': amount,
        'description': description,
        'date': Timestamp.fromDate(date),
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Marks a bill-type envelope as paid and stores payment reference info
  /// so it can be reverted on deletion.
  Future<void> markBillEnvelopeAsPaid({
    required String envelopeId,
    required double paidAmount,
    required String paidFromWalletId,
    String? paidWalletTransactionId,
  }) async {
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .doc(envelopeId)
        .update({
          'budgetAmount': paidAmount,
          'remainingAmount': 0.0,
          'paidFromWalletId': paidFromWalletId,
          'paidWalletTransactionId': paidWalletTransactionId,
          'paidAt': DateTime.now().toIso8601String(),
        });
  }

  Future<void> updateEnvelopeDetails({
    required String id,
    required String name,
    required String type,
    required String classification,
  }) async {
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .doc(id)
        .update({'name': name, 'type': type, 'classification': classification});
  }

  Future<void> deleteEnvelope(String id) async {
    try {
      final envelopeRef = _firestore
          .collection('users')
          .doc(uid)
          .collection('envelopes')
          .doc(id);

      final envelopeSnap = await envelopeRef.get();
      if (!envelopeSnap.exists) return;

      final data = envelopeSnap.data()!;
      final remainingAmount = (data['remainingAmount'] ?? 0.0).toDouble();
      final envelopeName = data['name'] ?? 'Budget';
      final walletId = data['fundedFromWalletId'] as String?;

      if (walletId != null && remainingAmount > 0) {
        // Legacy: Return unspent balance to the wallet atomically
        // (for envelopes that were created with the old wallet-deduction flow)
        final walletRef = _firestore
            .collection('users')
            .doc(uid)
            .collection('wallets')
            .doc(walletId);
        final walletTxRef = walletRef.collection('transactions').doc();

        await _firestore.runTransaction((transaction) async {
          final walletSnap = await transaction.get(walletRef);
          if (!walletSnap.exists) {
            // Wallet was deleted — just delete the envelope
            transaction.delete(envelopeRef);
            return;
          }

          final walletBalance = (walletSnap.data()?['balance'] ?? 0.0)
              .toDouble();

          // Return remaining to wallet
          transaction.update(walletRef, {
            'balance': walletBalance + remainingAmount,
          });

          // Record wallet transaction (income — money returned)
          transaction.set(walletTxRef, {
            'type': 'income',
            'amount': remainingAmount,
            'description': 'Refund: $envelopeName',
            'date': Timestamp.fromDate(DateTime.now()),
            'createdAt': FieldValue.serverTimestamp(),
          });

          // Delete the envelope
          transaction.delete(envelopeRef);
        });
      } else {
        // Envelope was funded from Ready to Assign — just delete it.
        // The unallocated balance automatically increases since we subtract
        // envelope budgets in the balance calculation.
        await envelopeRef.delete();
      }

      await ActivityLogService.log(
        type: ActivityType.envelopeDeleted,
        description: 'Deleted envelope "$envelopeName"',
        metadata: {'envelopeId': id, 'refundedAmount': remainingAmount},
      );
    } catch (e) {
      debugPrint("Error deleting envelope: $e");
      rethrow;
    }
  }

  /// Updates a local envelope expense and all of its persisted links atomically.
  Future<void> updateTransaction({
    required String transactionId,
    required String envelopeId,
    required String walletId,
    required String walletName,
    required double amount,
    required String productName,
    required DateTime date,
  }) async {
    final description = productName.trim();
    if (!amount.isFinite || amount < 0.01 || amount > 9999999.99) {
      throw ArgumentError(
        'Expense amount must be between ₱0.01 and ₱9,999,999.99.',
      );
    }
    if (description.isEmpty || description.length > 200) {
      throw ArgumentError(
        'Expense description must be between 1 and 200 characters.',
      );
    }
    if (date.isAfter(DateTime.now())) {
      throw ArgumentError('Expense date cannot be in the future.');
    }

    final userDoc = _firestore.collection('users').doc(uid);
    final rootTransactionRef = userDoc
        .collection('transactions')
        .doc(transactionId);
    final targetEnvelopeRef = userDoc.collection('envelopes').doc(envelopeId);
    final targetWalletRef = userDoc.collection('wallets').doc(walletId);

    await _firestore.runTransaction((transaction) async {
      // Read the root first; every old value is derived from this persisted record.
      final rootSnapshot = await transaction.get(rootTransactionRef);
      if (!rootSnapshot.exists) throw ArgumentError('Transaction not found.');
      final root = rootSnapshot.data()!;
      final oldEnvelopeId = root['envelopeId'] as String?;
      final oldWalletId = root['walletId'] as String?;
      final oldWalletTransactionId = root['walletTransactionId'] as String?;
      final oldAmount = (root['amount'] as num?)?.toDouble();
      final isBankLinked =
          root['source'] == 'bank' ||
          root['linkedBankId'] != null ||
          root['linkedBankTransactionId'] != null;
      if (root['type'] != 'expense' ||
          isBankLinked ||
          oldEnvelopeId == null ||
          oldEnvelopeId.isEmpty ||
          oldWalletId == null ||
          oldWalletId.isEmpty ||
          oldWalletTransactionId == null ||
          oldWalletTransactionId.isEmpty ||
          oldAmount == null ||
          !oldAmount.isFinite ||
          oldAmount < 0.01) {
        throw ArgumentError(
          'Only local envelope expenses with an account link can be edited.',
        );
      }

      final oldEnvelopeRef = userDoc.collection('envelopes').doc(oldEnvelopeId);
      final oldWalletRef = userDoc.collection('wallets').doc(oldWalletId);
      final oldWalletTransactionRef = oldWalletRef
          .collection('transactions')
          .doc(oldWalletTransactionId);

      // All reads occur before writes, including duplicate targets when unchanged.
      final oldEnvelopeSnapshot = await transaction.get(oldEnvelopeRef);
      final targetEnvelopeSnapshot = oldEnvelopeId == envelopeId
          ? oldEnvelopeSnapshot
          : await transaction.get(targetEnvelopeRef);
      final oldWalletSnapshot = await transaction.get(oldWalletRef);
      final targetWalletSnapshot = oldWalletId == walletId
          ? oldWalletSnapshot
          : await transaction.get(targetWalletRef);
      final oldWalletTransactionSnapshot = await transaction.get(
        oldWalletTransactionRef,
      );

      if (!oldEnvelopeSnapshot.exists || !targetEnvelopeSnapshot.exists) {
        throw ArgumentError('Envelope not found.');
      }
      if (!oldWalletSnapshot.exists || !targetWalletSnapshot.exists) {
        throw ArgumentError('Wallet not found.');
      }
      if (!oldWalletTransactionSnapshot.exists) {
        throw ArgumentError(
          'This transaction is missing its account record and cannot be edited.',
        );
      }

      final oldWalletTransaction = oldWalletTransactionSnapshot.data()!;
      if (oldWalletTransaction['type'] != 'expense' ||
          oldWalletTransaction['operationType'] != 'envelopeExpense' ||
          oldWalletTransaction['rootTransactionId'] != transactionId) {
        throw ArgumentError(
          'This transaction is not a local envelope expense.',
        );
      }

      final targetEnvelope = targetEnvelopeSnapshot.data()!;
      final targetWallet = targetWalletSnapshot.data()!;
      if ((targetEnvelope['type'] ?? 'spending') == 'bill') {
        throw ArgumentError(
          'Bill envelopes cannot be selected for an expense.',
        );
      }
      if (targetWallet['includeInBudget'] == false) {
        throw ArgumentError('Select a wallet that is included in your budget.');
      }

      final oldEnvelopeRemaining =
          ((oldEnvelopeSnapshot.data()?['remainingAmount'] ?? 0.0) as num)
              .toDouble();
      final targetEnvelopeRemaining =
          ((targetEnvelope['remainingAmount'] ?? 0.0) as num).toDouble();
      final oldWalletBalance =
          ((oldWalletSnapshot.data()?['balance'] ?? 0.0) as num).toDouble();
      final targetWalletBalance = ((targetWallet['balance'] ?? 0.0) as num)
          .toDouble();
      if (!oldEnvelopeRemaining.isFinite || !targetEnvelopeRemaining.isFinite) {
        throw StateError('An envelope has an invalid remaining balance.');
      }
      if (!oldWalletBalance.isFinite ||
          oldWalletBalance < 0 ||
          !targetWalletBalance.isFinite ||
          targetWalletBalance < 0) {
        throw StateError('A selected wallet has an invalid balance.');
      }

      final sameEnvelope = oldEnvelopeId == envelopeId;
      final sameWallet = oldWalletId == walletId;
      final updatedOldEnvelope = oldEnvelopeRemaining + oldAmount;
      final updatedTargetEnvelope = targetEnvelopeRemaining - amount;
      final updatedOldWallet = oldWalletBalance + oldAmount;
      final updatedTargetWallet = targetWalletBalance - amount;
      final sameEnvelopeResult = oldEnvelopeRemaining + oldAmount - amount;
      final sameWalletResult = oldWalletBalance + oldAmount - amount;
      if (!updatedOldEnvelope.isFinite ||
          !updatedTargetEnvelope.isFinite ||
          !sameEnvelopeResult.isFinite) {
        throw StateError('The updated envelope balance is invalid.');
      }
      if ((!sameWallet && updatedTargetWallet < 0) ||
          (sameWallet && sameWalletResult < 0) ||
          !updatedOldWallet.isFinite ||
          !updatedTargetWallet.isFinite ||
          !sameWalletResult.isFinite) {
        final available = sameWallet
            ? oldWalletBalance + oldAmount
            : targetWalletBalance;
        throw ArgumentError(
          'Updated expense amount exceeds the account balance (₱${available.toStringAsFixed(2)}).',
        );
      }

      if (sameEnvelope) {
        transaction.update(oldEnvelopeRef, {
          'remainingAmount': sameEnvelopeResult,
        });
      } else {
        transaction.update(oldEnvelopeRef, {
          'remainingAmount': updatedOldEnvelope,
        });
        transaction.update(targetEnvelopeRef, {
          'remainingAmount': updatedTargetEnvelope,
        });
      }
      if (sameWallet) {
        transaction.update(oldWalletRef, {'balance': sameWalletResult});
      } else {
        transaction.update(oldWalletRef, {'balance': updatedOldWallet});
        transaction.update(targetWalletRef, {'balance': updatedTargetWallet});
      }

      final selectedWalletName = (targetWallet['name'] as String?)?.trim();
      final resolvedWalletName = selectedWalletName?.isNotEmpty == true
          ? selectedWalletName!
          : walletName.trim();
      final rootUpdate = <String, dynamic>{
        'envelopeId': envelopeId,
        'walletId': walletId,
        'walletName': resolvedWalletName,
        'walletTransactionId': oldWalletTransactionId,
        'amount': amount,
        'productName': description,
        'timestamp': Timestamp.fromDate(date),
      };
      if (sameWallet) {
        transaction.update(oldWalletTransactionRef, {
          'type': 'expense',
          'operationType': 'envelopeExpense',
          'envelopeId': envelopeId,
          'rootTransactionId': transactionId,
          'amount': amount,
          'description': description,
          'date': Timestamp.fromDate(date),
        });
      } else {
        final destinationWalletTransactionRef = targetWalletRef
            .collection('transactions')
            .doc();
        transaction.delete(oldWalletTransactionRef);
        transaction.set(destinationWalletTransactionRef, {
          'type': 'expense',
          'operationType': 'envelopeExpense',
          'envelopeId': envelopeId,
          'rootTransactionId': transactionId,
          'amount': amount,
          'description': description,
          'date': Timestamp.fromDate(date),
          'createdAt': FieldValue.serverTimestamp(),
        });
        rootUpdate['walletTransactionId'] = destinationWalletTransactionRef.id;
      }
      transaction.update(rootTransactionRef, rootUpdate);
    });
  }

  /// Deletes a transaction and reverts the envelope's remainingAmount when
  /// that transaction currently affects the budget.
  ///
  /// For simulator-linked bank transactions, deletion also removes the bank
  /// category markers so the imported transaction returns to Uncategorized.
  Future<void> deleteTransaction({
    required String transactionId,
    required String envelopeId,
    required double amount,
  }) async {
    final userDoc = _firestore.collection('users').doc(uid);
    final envelopeDoc = userDoc.collection('envelopes').doc(envelopeId);
    final transactionDoc = userDoc
        .collection('transactions')
        .doc(transactionId);

    // Resolve related documents before the atomic transaction. Older wallet
    // records may not include a direct wallet-transaction ID, so retain the
    // description-and-amount fallback only for real app wallets.
    final txSnap = await transactionDoc.get();
    final txData = txSnap.data();
    final walletId = txData?['walletId'] as String?;
    final productName = txData?['productName'] as String?;
    final linkedWalletTransactionId = txData?['walletTransactionId'] as String?;
    final hasBudgetImpact = txData?['budgetImpactActive'] != false;
    final isSimulatorBankTransaction =
        txData?['source'] == 'bank' && txData?['importSource'] == 'simulator';
    final linkedBankTransactionId =
        txData?['linkedBankTransactionId'] as String?;

    DocumentReference<Map<String, dynamic>>? walletTxRef;
    DocumentReference<Map<String, dynamic>>? walletRef;
    if (walletId != null && walletId.isNotEmpty) {
      walletRef = userDoc.collection('wallets').doc(walletId);

      if (linkedWalletTransactionId != null &&
          linkedWalletTransactionId.isNotEmpty) {
        walletTxRef = walletRef
            .collection('transactions')
            .doc(linkedWalletTransactionId);
      } else {
        final walletTxQuery = await walletRef
            .collection('transactions')
            .where('description', isEqualTo: productName)
            .where('amount', isEqualTo: amount)
            .limit(1)
            .get();
        if (walletTxQuery.docs.isNotEmpty) {
          walletTxRef = walletTxQuery.docs.first.reference;
        }
      }
    }

    final linkedBankTransactionRef =
        isSimulatorBankTransaction &&
            linkedBankTransactionId != null &&
            linkedBankTransactionId.isNotEmpty
        ? userDoc
              .collection('linkedBankTransactions')
              .doc(linkedBankTransactionId)
        : null;

    await _firestore.runTransaction((transaction) async {
      // ALL READS FIRST
      final envSnapshot = await transaction.get(envelopeDoc);
      if (!envSnapshot.exists) throw Exception("Envelope not found!");

      final currentRemaining = (envSnapshot.data()?['remainingAmount'] ?? 0.0)
          .toDouble();

      double? walletBalance;
      if (walletRef != null) {
        final walletSnap = await transaction.get(walletRef);
        if (walletSnap.exists) {
          walletBalance = (walletSnap.data()?['balance'] ?? 0.0).toDouble();
        }
      }

      DocumentSnapshot<Map<String, dynamic>>? linkedBankTransactionSnapshot;
      if (linkedBankTransactionRef != null) {
        linkedBankTransactionSnapshot = await transaction.get(
          linkedBankTransactionRef,
        );
      }

      // ALL WRITES AFTER
      if (hasBudgetImpact) {
        final newRemaining = currentRemaining + amount;
        transaction.update(envelopeDoc, {'remainingAmount': newRemaining});
      }

      transaction.delete(transactionDoc);

      // Revert the wallet only while its matching transaction still exists.
      // This avoids a second refund when an older wallet entry was already
      // deleted before its orphaned envelope transaction is removed.
      if (walletRef != null && walletBalance != null && walletTxRef != null) {
        transaction.update(walletRef, {'balance': walletBalance + amount});
        transaction.delete(walletTxRef);
      }

      // A simulator bank transaction has no app wallet to refund. Instead,
      // clear its category link so it reappears as Uncategorized in the bank.
      if (linkedBankTransactionRef != null &&
          linkedBankTransactionSnapshot != null &&
          linkedBankTransactionSnapshot.exists) {
        transaction.update(linkedBankTransactionRef, {
          'envelopeId': FieldValue.delete(),
          'envelopeName': FieldValue.delete(),
          'envTransactionId': FieldValue.delete(),
          'budgetImpactActive': FieldValue.delete(),
        });
      }
    });
  }

  /// Records a regular expense against a spending envelope and wallet.
  ///
  /// Both balances and transaction records are updated atomically so an
  /// insufficient envelope or wallet can never leave a partial deduction.
  Future<void> recordExpense({
    required String envelopeId,
    required double amount,
    required String productName,
    required String walletId,
    required String walletName,
    required DateTime date,
  }) async {
    final description = productName.trim();
    if (!amount.isFinite || amount < 0.01 || amount > 9999999.99) {
      throw ArgumentError(
        'Expense amount must be between ₱0.01 and ₱9,999,999.99.',
      );
    }
    if (description.length > 200) {
      throw ArgumentError('Expense description cannot exceed 200 characters.');
    }
    if (date.isAfter(DateTime.now())) {
      throw ArgumentError('Expense date cannot be in the future.');
    }

    final userDoc = _firestore.collection('users').doc(uid);
    final envelopeRef = userDoc.collection('envelopes').doc(envelopeId);
    final walletRef = userDoc.collection('wallets').doc(walletId);
    final transactionRef = userDoc.collection('transactions').doc();
    final walletTransactionRef = walletRef.collection('transactions').doc();

    await _firestore.runTransaction((transaction) async {
      final envelopeSnapshot = await transaction.get(envelopeRef);
      final walletSnapshot = await transaction.get(walletRef);

      if (!envelopeSnapshot.exists) {
        throw Exception('Envelope not found.');
      }
      if (!walletSnapshot.exists) {
        throw Exception('Wallet not found.');
      }

      final envelopeData = envelopeSnapshot.data()!;
      final walletData = walletSnapshot.data()!;
      if ((envelopeData['type'] ?? 'spending') == 'bill') {
        throw ArgumentError('Bills must be paid from the Bills screen.');
      }
      if (walletData['includeInBudget'] == false) {
        throw ArgumentError('Select a wallet that is included in your budget.');
      }

      final envelopeBalance = ((envelopeData['remainingAmount'] ?? 0.0) as num)
          .toDouble();
      final walletBalance = ((walletData['balance'] ?? 0.0) as num).toDouble();
      if (!envelopeBalance.isFinite) {
        throw StateError('The envelope has an invalid remaining balance.');
      }
      if (!walletBalance.isFinite || walletBalance < 0) {
        throw StateError('The selected wallet has an invalid balance.');
      }
      if (amount > walletBalance) {
        throw ArgumentError(
          'Expense amount exceeds the account balance (₱${walletBalance.toStringAsFixed(2)}).',
        );
      }

      transaction.update(envelopeRef, {
        'remainingAmount': envelopeBalance - amount,
      });
      transaction.update(walletRef, {'balance': walletBalance - amount});
      transaction.set(transactionRef, {
        'id': transactionRef.id,
        'envelopeId': envelopeId,
        'amount': amount,
        'productName': description,
        'walletId': walletId,
        'walletName': walletName,
        'walletTransactionId': walletTransactionRef.id,
        'type': 'expense',
        'timestamp': Timestamp.fromDate(date),
      });
      transaction.set(walletTransactionRef, {
        'type': 'expense',
        'operationType': 'envelopeExpense',
        'envelopeId': envelopeId,
        'rootTransactionId': transactionRef.id,
        'amount': amount,
        'description': description,
        'date': Timestamp.fromDate(date),
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> addTransaction({
    required String envelopeId,
    required double amount,
    required String productName,
    bool isBill = false,
    String? billId,
    String? walletId,
    String? walletName,
  }) async {
    final envelopeDoc = _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .doc(envelopeId);
    final transactionDoc = _firestore
        .collection('users')
        .doc(uid)
        .collection('transactions')
        .doc();

    await _firestore.runTransaction((transaction) async {
      final envSnapshot = await transaction.get(envelopeDoc);
      if (!envSnapshot.exists) throw Exception("Envelope not found!");

      double currentRemaining = (envSnapshot.data()?['remainingAmount'] ?? 0.0)
          .toDouble();

      transaction.update(envelopeDoc, {
        'remainingAmount': currentRemaining - amount,
      });

      if (isBill && billId != null) {
        final billDoc = _firestore
            .collection('users')
            .doc(uid)
            .collection('bills')
            .doc(billId);
        transaction.update(billDoc, {'isPaid': true, 'paidAmount': amount});
      }

      transaction.set(transactionDoc, {
        'id': transactionDoc.id,
        'envelopeId': envelopeId,
        'amount': amount,
        'productName': productName,
        'walletId': walletId,
        'walletName': walletName,
        'timestamp': FieldValue.serverTimestamp(),
      });
    });

    // Activity log is best-effort — don't let a logging failure
    // propagate to callers when the actual transaction succeeded.
    try {
      await ActivityLogService.log(
        type: ActivityType.expenseLogged,
        description:
            'Logged expense "$productName" for \u20B1${amount.toStringAsFixed(2)}',
        metadata: {
          'envelopeId': envelopeId,
          'amount': amount,
          'productName': productName,
        },
      );
    } catch (_) {
      // Non-critical: swallow activity log failures.
    }
  }

  Stream<List<Map<String, dynamic>>> getTransactions() {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('transactions')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.data()).toList());
  }

  Future<void> markBillAsPaid(EnvelopeModel envelope) async {
    final docRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .doc(envelope.id);

    await _firestore.runTransaction((transaction) async {
      transaction.update(docRef, {'remainingAmount': 0.0, 'isPaid': true});

      final txDoc = _firestore
          .collection('users')
          .doc(uid)
          .collection('transactions')
          .doc();
      transaction.set(txDoc, {
        'id': txDoc.id,
        'envelopeId': envelope.id,
        'productName': "Paid: ${envelope.name}",
        'amount': envelope.budgetAmount,
        'timestamp': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Increments the user's [monthlyIncome] field by [amount].
  @Deprecated(
    'No longer needed - wallet transactions handle balance updates directly',
  )
  Future<void> depositIncome({required double amount}) async {
    await _firestore.collection('users').doc(uid).update({
      'monthlyIncome': FieldValue.increment(amount),
    });
  }

  /// Pure function — computes per-envelope deltas for the 50/30/20 rule.
  ///
  /// Returns a record with:
  /// - [needsDeltas]: map of envelopeId → amount to add (50% of income,
  ///   distributed proportionally by [budgetAmount])
  /// - [wantsDeltas]: map of envelopeId → amount to add (30% of income,
  ///   distributed proportionally by [budgetAmount])
  /// - [savingsPortion]: 20% of income, rounded to 2 decimal places
  ///
  /// If [needsEnvelopes] or [wantsEnvelopes] is empty, the corresponding
  /// delta map is empty (the caller handles the unallocated portion).
  static ({
    Map<String, double> needsDeltas,
    Map<String, double> wantsDeltas,
    double savingsPortion,
  })
  compute5030Allocation({
    required double incomeAmount,
    required List<EnvelopeModel> needsEnvelopes,
    required List<EnvelopeModel> wantsEnvelopes,
  }) {
    double round2(double v) => (v * 100).roundToDouble() / 100;

    final needsPortion = round2(incomeAmount * 0.50);
    final wantsPortion = round2(incomeAmount * 0.30);
    final savingsPortion = round2(incomeAmount * 0.20);

    Map<String, double> distribute(
      double portion,
      List<EnvelopeModel> envelopes,
    ) {
      if (envelopes.isEmpty) return {};
      final totalBudget = envelopes.fold(0.0, (acc, e) => acc + e.budgetAmount);
      if (totalBudget <= 0) {
        // Equal distribution when all budgets are zero
        final share = round2(portion / envelopes.length);
        return {for (final e in envelopes) e.id: share};
      }
      return {
        for (final e in envelopes)
          e.id: round2(portion * (e.budgetAmount / totalBudget)),
      };
    }

    return (
      needsDeltas: distribute(needsPortion, needsEnvelopes),
      wantsDeltas: distribute(wantsPortion, wantsEnvelopes),
      savingsPortion: savingsPortion,
    );
  }

  /// Records an auto-allocated income deposit as one reversible operation.
  ///
  /// Every wallet income leg, envelope allocation, and savings total is linked
  /// through one operation document so deleting any displayed income leg
  /// reverses the entire allocation safely.
  Future<void> recordIncomeWithAllocation({
    required String primaryWalletId,
    required String savingsWalletId,
    required double primaryWalletAmount,
    required double savingsWalletAmount,
    required String description,
    required DateTime date,
    required Map<String, double> needsDeltas,
    required Map<String, double> wantsDeltas,
    required double savingsPortion,
  }) async {
    final userDoc = _firestore.collection('users').doc(uid);
    final walletsRef = userDoc.collection('wallets');
    final primaryWalletRef = walletsRef.doc(primaryWalletId);
    final savingsWalletRef = walletsRef.doc(savingsWalletId);
    final primaryTransactionRef = primaryWalletRef
        .collection('transactions')
        .doc();
    final savingsTransactionRef = savingsWalletId == primaryWalletId
        ? null
        : savingsWalletRef.collection('transactions').doc();
    final operationRef = userDoc.collection('walletOperations').doc();
    final envelopeDeltas = <String, double>{...needsDeltas};
    for (final entry in wantsDeltas.entries) {
      envelopeDeltas.update(
        entry.key,
        (current) => current + entry.value,
        ifAbsent: () => entry.value,
      );
    }
    final envelopeRefs = {
      for (final envelopeId in envelopeDeltas.keys)
        envelopeId: userDoc.collection('envelopes').doc(envelopeId),
    };

    await _firestore.runTransaction((transaction) async {
      final userSnapshot = await transaction.get(userDoc);
      final primaryWalletSnapshot = await transaction.get(primaryWalletRef);
      final savingsWalletSnapshot = savingsWalletId == primaryWalletId
          ? null
          : await transaction.get(savingsWalletRef);
      final envelopeSnapshots =
          <String, DocumentSnapshot<Map<String, dynamic>>>{
            for (final entry in envelopeRefs.entries)
              entry.key: await transaction.get(entry.value),
          };

      if (!userSnapshot.exists) throw Exception('User not found.');
      if (!primaryWalletSnapshot.exists) throw Exception('Wallet not found.');
      if (savingsWalletSnapshot != null && !savingsWalletSnapshot.exists) {
        throw Exception('Savings wallet not found.');
      }
      for (final snapshot in envelopeSnapshots.values) {
        if (!snapshot.exists) throw Exception('Envelope not found.');
      }

      final primaryBalance =
          ((primaryWalletSnapshot.data()?['balance'] ?? 0.0) as num).toDouble();
      final savingsBalance = savingsWalletSnapshot == null
          ? 0.0
          : ((savingsWalletSnapshot.data()?['balance'] ?? 0.0) as num)
                .toDouble();
      final totalSavings =
          ((userSnapshot.data()?['totalSavings'] ?? 0.0) as num).toDouble();
      final walletLegs = <Map<String, dynamic>>[
        {
          'walletId': primaryWalletId,
          'transactionId': primaryTransactionRef.id,
          'amount': primaryWalletAmount,
        },
      ];

      if (savingsTransactionRef != null && savingsWalletAmount > 0) {
        walletLegs.add({
          'walletId': savingsWalletId,
          'transactionId': savingsTransactionRef.id,
          'amount': savingsWalletAmount,
        });
      }

      transaction.update(primaryWalletRef, {
        'balance': primaryBalance + primaryWalletAmount,
      });
      if (savingsTransactionRef != null && savingsWalletAmount > 0) {
        transaction.update(savingsWalletRef, {
          'balance': savingsBalance + savingsWalletAmount,
        });
      }
      for (final entry in envelopeRefs.entries) {
        final current =
            ((envelopeSnapshots[entry.key]?.data()?['remainingAmount'] ?? 0.0)
                    as num)
                .toDouble();
        transaction.update(entry.value, {
          'remainingAmount': current + envelopeDeltas[entry.key]!,
        });
      }
      transaction.update(userDoc, {
        'totalSavings': totalSavings + savingsPortion,
      });
      transaction.set(operationRef, {
        'type': 'incomeAllocation',
        'walletLegs': walletLegs,
        'envelopeDeltas': envelopeDeltas,
        'savingsPortion': savingsPortion,
      });
      transaction.set(primaryTransactionRef, {
        'type': 'income',
        'operationType': 'incomeAllocation',
        'operationId': operationRef.id,
        'amount': primaryWalletAmount,
        'description': description,
        'date': Timestamp.fromDate(date),
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (savingsTransactionRef != null && savingsWalletAmount > 0) {
        transaction.set(savingsTransactionRef, {
          'type': 'income',
          'operationType': 'incomeAllocation',
          'operationId': operationRef.id,
          'amount': savingsWalletAmount,
          'description': '20% Savings from income',
          'date': Timestamp.fromDate(date),
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  /// Applies the computed 50/30/20 deltas to Firestore in a batch write.
  ///
  /// - Increments each envelope's [remainingAmount] by its delta value.
  /// - Increments the user's [totalSavings] by the savings portion derived
  ///   from the deltas (the caller must pass the savings amount separately
  ///   via [savingsPortion]).
  ///
  /// [needsDeltas] and [wantsDeltas] are maps of envelopeId → amountToAdd.
  /// [savingsPortion] is the 20% savings amount to add to [totalSavings].
  Future<void> apply5030Allocation({
    required Map<String, double> needsDeltas,
    required Map<String, double> wantsDeltas,
    required double savingsPortion,
  }) async {
    final batch = _firestore.batch();
    final envelopesRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes');

    // Apply needs deltas
    for (final entry in needsDeltas.entries) {
      batch.update(envelopesRef.doc(entry.key), {
        'remainingAmount': FieldValue.increment(entry.value),
      });
    }

    // Apply wants deltas
    for (final entry in wantsDeltas.entries) {
      batch.update(envelopesRef.doc(entry.key), {
        'remainingAmount': FieldValue.increment(entry.value),
      });
    }

    // Update user document: increment totalSavings
    final userRef = _firestore.collection('users').doc(uid);
    batch.update(userRef, {
      'totalSavings': FieldValue.increment(savingsPortion),
    });

    await batch.commit();
  }
}

final envelopeServiceProvider = Provider<EnvelopeService?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  return EnvelopeService(user.uid);
});

final envelopesStreamProvider = StreamProvider<List<EnvelopeModel>>((ref) {
  final service = ref.watch(envelopeServiceProvider);
  if (service == null) return Stream.value([]);
  return service.getEnvelopes();
});
