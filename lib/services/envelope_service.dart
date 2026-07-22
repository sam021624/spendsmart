import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/services/activity_log_service.dart';
import '../models/envelope_model.dart';

class EnvelopeService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String uid;

  EnvelopeService(this.uid);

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

        final walletBalance =
            (walletSnap.data()?['balance'] ?? 0.0).toDouble();
        if (amount > walletBalance) {
          throw ArgumentError(
              'Allocation amount exceeds the wallet balance.');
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
  }) async {
    if (amount <= 0) {
      throw ArgumentError('Budget amount must be greater than zero.');
    }

    // Server-side validation: compute current unallocated balance
    final userDoc = _firestore.collection('users').doc(uid);

    final walletsSnap = await userDoc.collection('wallets').get();
    final envelopesSnap = await userDoc.collection('envelopes').get();

    final totalWalletBalance = walletsSnap.docs
        .where((doc) {
          final data = doc.data();
          final isDebit = (data['accountClassification'] ?? 'debit') == 'debit';
          final includeInBudget = data['includeInBudget'] ?? true;
          return isDebit && includeInBudget;
        })
        .fold(0.0, (sum, doc) => sum + ((doc.data()['balance'] ?? 0.0) as num).toDouble());

    final totalEnvelopeRemaining = envelopesSnap.docs
        .fold(0.0, (sum, doc) => sum + ((doc.data()['remainingAmount'] ?? 0.0) as num).toDouble());

    final userData = await userDoc.get();
    final vault = ((userData.data()?['totalSavings'] ?? 0.0) as num).toDouble();

    final goalsSnap = await userDoc.collection('goals').get();
    final totalGoals = goalsSnap.docs
        .fold(0.0, (sum, doc) => sum + ((doc.data()['currentAmount'] ?? 0.0) as num).toDouble());

    final available = totalWalletBalance - totalEnvelopeRemaining - totalGoals - vault;

    if (amount > available) {
      throw ArgumentError(
        'Insufficient Ready to Assign balance. Available: ₱${available.toStringAsFixed(2)}',
      );
    }

    final docRef = userDoc.collection('envelopes').doc();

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

    await ActivityLogService.log(
      type: ActivityType.envelopeCreated,
      description: 'Created envelope "$name" ($category, resets $resetPeriod) from Ready to Assign',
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

    // Server-side validation
    final userDoc = _firestore.collection('users').doc(uid);

    final walletsSnap = await userDoc.collection('wallets').get();
    final envelopesSnap = await userDoc.collection('envelopes').get();

    final totalWalletBalance = walletsSnap.docs
        .where((doc) {
          final data = doc.data();
          final isDebit = (data['accountClassification'] ?? 'debit') == 'debit';
          final includeInBudget = data['includeInBudget'] ?? true;
          return isDebit && includeInBudget;
        })
        .fold(0.0, (sum, doc) => sum + ((doc.data()['balance'] ?? 0.0) as num).toDouble());

    final totalEnvelopeRemaining = envelopesSnap.docs
        .fold(0.0, (sum, doc) => sum + ((doc.data()['remainingAmount'] ?? 0.0) as num).toDouble());

    final userData = await userDoc.get();
    final vault = ((userData.data()?['totalSavings'] ?? 0.0) as num).toDouble();

    final goalsSnap = await userDoc.collection('goals').get();
    final totalGoals = goalsSnap.docs
        .fold(0.0, (sum, doc) => sum + ((doc.data()['currentAmount'] ?? 0.0) as num).toDouble());

    final available = totalWalletBalance - totalEnvelopeRemaining - totalGoals - vault;

    if (amount > available) {
      throw ArgumentError(
        'Insufficient Ready to Assign balance. Available: ₱${available.toStringAsFixed(2)}',
      );
    }

    final envelopeRef = userDoc.collection('envelopes').doc(envelopeId);

    await _firestore.runTransaction((transaction) async {
      final envelopeSnap = await transaction.get(envelopeRef);
      if (!envelopeSnap.exists) throw Exception('Envelope not found.');

      final currentBudget =
          (envelopeSnap.data()?['budgetAmount'] ?? 0.0).toDouble();
      final currentRemaining =
          (envelopeSnap.data()?['remainingAmount'] ?? 0.0).toDouble();

      transaction.update(envelopeRef, {
        'budgetAmount': currentBudget + amount,
        'remainingAmount': currentRemaining + amount,
      });
    });

    await ActivityLogService.log(
      type: ActivityType.budgetAdjusted,
      description: 'Funded envelope with ${formatPeso(amount)} from Ready to Assign',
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

      final walletBalance =
          (walletSnap.data()?['balance'] ?? 0.0).toDouble();
      if (amount > walletBalance) {
        throw ArgumentError(
            'Allocation amount exceeds the wallet balance.');
      }

      final currentBudget =
          (envelopeSnap.data()?['budgetAmount'] ?? 0.0).toDouble();
      final currentRemaining =
          (envelopeSnap.data()?['remainingAmount'] ?? 0.0).toDouble();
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
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('envelopes')
          .doc(id)
          .update({'budgetAmount': newBudget, 'remainingAmount': newRemaining});
    } catch (e) {
      print("Error updating budget: $e");
    }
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
        .update({
      'name': name,
      'type': type,
      'classification': classification,
    });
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

          final walletBalance =
              (walletSnap.data()?['balance'] ?? 0.0).toDouble();

          // Return remaining to wallet
          transaction.update(
              walletRef, {'balance': walletBalance + remainingAmount});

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

  /// Updates an existing transaction's productName and/or amount.
  /// Adjusts the envelope's remainingAmount by the difference.
  Future<void> updateTransaction({
    required String transactionId,
    required String envelopeId,
    required double oldAmount,
    required double newAmount,
    required String newProductName,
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
        .doc(transactionId);

    await _firestore.runTransaction((transaction) async {
      final envSnapshot = await transaction.get(envelopeDoc);
      if (!envSnapshot.exists) throw Exception("Envelope not found!");

      final currentRemaining =
          (envSnapshot.data()?['remainingAmount'] ?? 0.0).toDouble();

      // Adjust: revert old amount, apply new amount
      final newRemaining = currentRemaining + oldAmount - newAmount;

      transaction.update(envelopeDoc, {
        'remainingAmount': newRemaining,
      });

      transaction.update(transactionDoc, {
        'amount': newAmount,
        'productName': newProductName,
      });
    });
  }

  /// Deletes a transaction and reverts the envelope's remainingAmount.
  /// Also reverts the wallet balance if the transaction has a walletId.
  Future<void> deleteTransaction({
    required String transactionId,
    required String envelopeId,
    required double amount,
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
        .doc(transactionId);

    // Read the transaction to check for walletId BEFORE the transaction
    final txSnap = await transactionDoc.get();
    final walletId = txSnap.data()?['walletId'] as String?;
    final productName = txSnap.data()?['productName'] as String?;

    // If there's a wallet, find the matching wallet transaction BEFORE the transaction
    DocumentReference<Map<String, dynamic>>? walletTxRef;
    DocumentReference<Map<String, dynamic>>? walletRef;
    if (walletId != null && walletId.isNotEmpty) {
      walletRef = _firestore
          .collection('users')
          .doc(uid)
          .collection('wallets')
          .doc(walletId);

      final walletTxQuery = await _firestore
          .collection('users')
          .doc(uid)
          .collection('wallets')
          .doc(walletId)
          .collection('transactions')
          .where('description', isEqualTo: productName)
          .where('amount', isEqualTo: amount)
          .limit(1)
          .get();

      if (walletTxQuery.docs.isNotEmpty) {
        walletTxRef = walletTxQuery.docs.first.reference;
      }
    }

    await _firestore.runTransaction((transaction) async {
      // ALL READS FIRST
      final envSnapshot = await transaction.get(envelopeDoc);
      if (!envSnapshot.exists) throw Exception("Envelope not found!");

      final currentRemaining =
          (envSnapshot.data()?['remainingAmount'] ?? 0.0).toDouble();
      final budgetAmount =
          (envSnapshot.data()?['budgetAmount'] ?? 0.0).toDouble();

      double? walletBalance;
      if (walletRef != null) {
        final walletSnap = await transaction.get(walletRef);
        if (walletSnap.exists) {
          walletBalance = (walletSnap.data()?['balance'] ?? 0.0).toDouble();
        }
      }

      // ALL WRITES AFTER
      final newRemaining = (currentRemaining + amount).clamp(0.0, budgetAmount);
      transaction.update(envelopeDoc, {
        'remainingAmount': newRemaining,
      });

      transaction.delete(transactionDoc);

      // Revert wallet balance
      if (walletRef != null && walletBalance != null) {
        transaction.update(walletRef, {
          'balance': walletBalance + amount,
        });
      }

      // Delete the wallet transaction
      if (walletTxRef != null) {
        transaction.delete(walletTxRef);
      }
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
  @Deprecated('No longer needed - wallet transactions handle balance updates directly')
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
      final totalBudget = envelopes.fold(
        0.0,
        (acc, e) => acc + e.budgetAmount,
      );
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
