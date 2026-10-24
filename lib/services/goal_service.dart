import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/services/activity_log_service.dart';
import '../models/goal_model.dart';
import '../models/wallet_model.dart';
import '../models/wallet_transaction_model.dart';

class GoalService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String uid;

  GoalService(this.uid);

  Stream<List<GoalModel>> getGoals() {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('goals')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => GoalModel.fromMap(doc.data()))
              .toList(),
        );
  }

  Future<void> addGoal(GoalModel goal) async {
    final docRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('goals')
        .doc();
    await docRef.set(goal.toMap()..['id'] = docRef.id);
  }

  Future<void> createGoal({
    required String title,
    required double target,
    String? deadline,
    required int iconCode,
    required Color color,
  }) async {
    final docRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('goals')
        .doc();

    final newGoal = GoalModel(
      id: docRef.id,
      title: title,
      targetAmount: target,
      currentAmount: 0.0,
      deadline: deadline,
      iconCode: iconCode,
      colorValue: color.toARGB32(),
    );

    await docRef.set(newGoal.toMap());

    await ActivityLogService.log(
      type: ActivityType.goalCreated,
      description:
          'Created goal "$title" — target \u20B1${target.toStringAsFixed(2)}',
      metadata: {'goalId': docRef.id, 'target': target, 'deadline': deadline},
    );
  }

  Future<void> createGoalWithInitial({
    required String title,
    required double target,
    required double initialAmount,
    String? deadline,
    required int iconCode,
    required Color color,
  }) async {
    final docRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('goals')
        .doc();

    final newGoal = GoalModel(
      id: docRef.id,
      title: title,
      targetAmount: target,
      currentAmount: initialAmount,
      deadline: deadline,
      iconCode: iconCode,
      colorValue: color.toARGB32(),
    );

    await docRef.set(newGoal.toMap());

    await ActivityLogService.log(
      type: ActivityType.goalCreated,
      description:
          'Created goal "$title" — target \u20B1${target.toStringAsFixed(2)}',
      metadata: {'goalId': docRef.id, 'target': target, 'deadline': deadline},
    );
  }

  /// Adds a contribution amount to a goal's currentAmount.
  /// Also records the contribution in a sub-collection for history tracking.
  Future<void> contributeToGoal(
    GoalModel goal,
    double amount, {
    String? walletId,
    String? walletName,
  }) async {
    final goalRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('goals')
        .doc(goal.id);

    await goalRef.update({'currentAmount': goal.currentAmount + amount});

    // Record contribution history
    await goalRef.collection('contributions').add({
      'amount': amount,
      'walletId': walletId,
      'walletName': walletName ?? 'Unknown',
      'date': FieldValue.serverTimestamp(),
    });

    await ActivityLogService.log(
      type: ActivityType.goalAllocated,
      description:
          'Saved \u20B1${amount.toStringAsFixed(2)} toward "${goal.title}"',
      metadata: {'goalId': goal.id, 'amount': amount},
    );
  }

  String _completedGoalWalletName(String goalTitle) {
    final name = 'Goal: ${goalTitle.trim()}';
    return name.length <= 50 ? name : name.substring(0, 50);
  }

  String _completedGoalWalletDescription(String goalTitle) {
    final description = 'Completed goal: ${goalTitle.trim()}';
    return description.length <= 200
        ? description
        : description.substring(0, 200);
  }

  /// Updates a goal's saved amount and, exactly once, turns the completed
  /// amount into a spendable wallet that remains excluded from the budget.
  String? _updateGoalAndCreateCompletionWallet({
    required Transaction transaction,
    required DocumentReference<Map<String, dynamic>> goalRef,
    required Map<String, dynamic> goalData,
    required double newCurrentAmount,
  }) {
    final targetAmount = ((goalData['targetAmount'] ?? 0.0) as num).toDouble();
    final rawCompletedWalletId = goalData['completedWalletId'];
    final completedWalletId =
        rawCompletedWalletId is String && rawCompletedWalletId.isNotEmpty
        ? rawCompletedWalletId
        : null;
    final goalUpdate = <String, dynamic>{'currentAmount': newCurrentAmount};

    if (targetAmount <= 0 ||
        newCurrentAmount < targetAmount ||
        completedWalletId != null) {
      transaction.update(goalRef, goalUpdate);
      return null;
    }

    final goalTitle = goalData['title'] as String? ?? 'Savings goal';
    final walletRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('wallets')
        .doc();

    transaction.set(walletRef, {
      'type': WalletType.other.name,
      'accountClassification': AccountClassification.debit.name,
      'name': _completedGoalWalletName(goalTitle),
      'balance': targetAmount,
      'includeInBudget': false,
      'completedGoalId': goalRef.id,
      'createdAt': FieldValue.serverTimestamp(),
    });
    transaction.set(walletRef.collection('transactions').doc(), {
      'type': WalletTransactionType.income.name,
      'amount': targetAmount,
      'description': _completedGoalWalletDescription(goalTitle),
      'date': Timestamp.fromDate(DateTime.now()),
      'createdAt': FieldValue.serverTimestamp(),
    });

    goalUpdate['completedWalletId'] = walletRef.id;
    goalUpdate['completedAt'] = FieldValue.serverTimestamp();
    transaction.update(goalRef, goalUpdate);
    return walletRef.id;
  }

  /// Creates the spendable budget wallet for a legacy goal that is already
  /// complete. The completion marker makes this safe to call repeatedly.
  Future<String?> ensureCompletedGoalWallet(String goalId) async {
    final goalRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('goals')
        .doc(goalId);

    final completedWalletId = await _firestore.runTransaction<String?>((
      transaction,
    ) async {
      final goalSnapshot = await transaction.get(goalRef);
      if (!goalSnapshot.exists) {
        throw Exception('Goal not found.');
      }

      final goalData = goalSnapshot.data()!;
      final currentAmount = ((goalData['currentAmount'] ?? 0.0) as num)
          .toDouble();
      final targetAmount = ((goalData['targetAmount'] ?? 0.0) as num)
          .toDouble();
      final existingWalletId = goalData['completedWalletId'] as String?;
      if (currentAmount < targetAmount || targetAmount <= 0) {
        return null;
      }

      if (existingWalletId != null && existingWalletId.isNotEmpty) {
        final walletRef = _firestore
            .collection('users')
            .doc(uid)
            .collection('wallets')
            .doc(existingWalletId);
        final walletSnapshot = await transaction.get(walletRef);
        if (walletSnapshot.exists &&
            walletSnapshot.data()?['completedGoalId'] == goalId &&
            walletSnapshot.data()?['includeInBudget'] != false) {
          transaction.update(walletRef, {'includeInBudget': false});
        }
        return null;
      }

      return _updateGoalAndCreateCompletionWallet(
        transaction: transaction,
        goalRef: goalRef,
        goalData: goalData,
        newCurrentAmount: currentAmount,
      );
    });

    if (completedWalletId != null) {
      await ActivityLogService.log(
        type: ActivityType.walletCreated,
        description: 'Created spendable wallet for completed goal',
        metadata: {'goalId': goalId, 'walletId': completedWalletId},
      );
    }
    return completedWalletId;
  }

  /// Atomically moves funds from a budget wallet into a goal. If this is the
  /// final contribution, the completed amount is created as a spendable wallet.
  Future<void> contributeFromWallet({
    required GoalModel goal,
    required String walletId,
    required String walletName,
    required double amount,
  }) async {
    if (amount < 0.01 || (amount * 100).round() / 100 != amount) {
      throw ArgumentError('Goal contribution must be at least ₱0.01.');
    }

    final userRef = _firestore.collection('users').doc(uid);
    final goalRef = userRef.collection('goals').doc(goal.id);
    final sourceWalletRef = userRef.collection('wallets').doc(walletId);
    final sourceTransactionRef = sourceWalletRef
        .collection('transactions')
        .doc();
    final contributionRef = goalRef.collection('contributions').doc();

    final completedWalletId = await _firestore.runTransaction<String?>((
      transaction,
    ) async {
      final goalSnapshot = await transaction.get(goalRef);
      final sourceWalletSnapshot = await transaction.get(sourceWalletRef);
      if (!goalSnapshot.exists) {
        throw Exception('Goal not found.');
      }
      if (!sourceWalletSnapshot.exists) {
        throw Exception('Source wallet not found.');
      }

      final goalData = goalSnapshot.data()!;
      final sourceWalletData = sourceWalletSnapshot.data()!;
      final currentAmount = ((goalData['currentAmount'] ?? 0.0) as num)
          .toDouble();
      final targetAmount = ((goalData['targetAmount'] ?? 0.0) as num)
          .toDouble();
      final remainingAmount = targetAmount - currentAmount;
      if (remainingAmount < 0.01 || amount > remainingAmount) {
        throw ArgumentError('Contribution exceeds the amount remaining.');
      }

      final accountClassification =
          (sourceWalletData['accountClassification'] as String? ?? 'debit')
              .toLowerCase()
              .replaceAll(RegExp(r'[\s-]+'), '_');
      final isDebit =
          accountClassification == 'debit' ||
          accountClassification == 'debit_account' ||
          accountClassification == 'debitaccount';
      if (!isDebit || sourceWalletData['includeInBudget'] == false) {
        throw ArgumentError(
          'Savings must come from a budget-included debit wallet.',
        );
      }

      final walletBalance = ((sourceWalletData['balance'] ?? 0.0) as num)
          .toDouble();
      if (amount > walletBalance) {
        throw ArgumentError('Contribution exceeds the wallet balance.');
      }

      final createdWalletId = _updateGoalAndCreateCompletionWallet(
        transaction: transaction,
        goalRef: goalRef,
        goalData: goalData,
        newCurrentAmount: currentAmount + amount,
      );
      transaction.update(sourceWalletRef, {'balance': walletBalance - amount});
      transaction.set(sourceTransactionRef, {
        'type': WalletTransactionType.expense.name,
        'amount': amount,
        'description': 'Savings: ${goal.title}',
        'date': Timestamp.fromDate(DateTime.now()),
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.set(contributionRef, {
        'amount': amount,
        'walletId': walletId,
        'walletName': walletName,
        'date': FieldValue.serverTimestamp(),
      });
      return createdWalletId;
    });

    await ActivityLogService.log(
      type: ActivityType.goalAllocated,
      description: 'Saved ₱${amount.toStringAsFixed(2)} toward "${goal.title}"',
      metadata: {'goalId': goal.id, 'amount': amount, 'walletId': walletId},
    );
    if (completedWalletId != null) {
      await ActivityLogService.log(
        type: ActivityType.walletCreated,
        description: 'Created spendable wallet for "${goal.title}"',
        metadata: {'goalId': goal.id, 'walletId': completedWalletId},
      );
    }
  }

  Future<void> updateGoal({
    required String goalId,
    required String title,
    required double targetAmount,
    String? deadline,
    required int colorValue,
    required int iconCode,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('goals')
        .doc(goalId)
        .update({
          'title': title,
          'targetAmount': targetAmount,
          'deadline': deadline,
          'colorValue': colorValue,
          'iconCode': iconCode,
        });
  }

  Future<void> updateGlobalSavings(double amount) async {
    try {
      final userRef = _firestore.collection('users').doc(uid);
      await userRef.update({'totalSavings': FieldValue.increment(amount)});
      await ActivityLogService.log(
        type: amount >= 0
            ? ActivityType.savingsDeposited
            : ActivityType.savingsDeposited,
        description: amount >= 0
            ? 'Moved \u20B1${amount.toStringAsFixed(2)} to savings vault'
            : 'Withdrew \u20B1${amount.abs().toStringAsFixed(2)} from savings vault',
        metadata: {'amount': amount},
      );
      debugPrint("Vault Updated: $amount");
    } catch (e) {
      debugPrint("Update failed, attempting merge set: $e");
      await _firestore.collection('users').doc(uid).set({
        'totalSavings': amount,
      }, SetOptions(merge: true));
    }
  }

  Future<void> allocateFromUnallocated(
    GoalModel goal,
    double amount,
    double currentUnallocated,
  ) async {
    if (currentUnallocated < amount) {
      throw Exception("Insufficient unallocated balance!");
    }

    await _firestore
        .collection('users')
        .doc(uid)
        .collection('goals')
        .doc(goal.id)
        .update({'currentAmount': goal.currentAmount + amount});

    await ActivityLogService.log(
      type: ActivityType.goalAllocated,
      description:
          'Allocated \u20b1${amount.toStringAsFixed(2)} from unallocated to "${goal.title}"',
      metadata: {'goalId': goal.id, 'amount': amount, 'source': 'unallocated'},
    );
  }

  Future<void> allocateToGoal(GoalModel goal, double amountToAllocate) async {
    final userRef = _firestore.collection('users').doc(uid);
    final goalRef = userRef.collection('goals').doc(goal.id);

    await _firestore.runTransaction((transaction) async {
      final userSnap = await transaction.get(userRef);

      double currentVault = (userSnap.data()?['totalSavings'] ?? 0.0)
          .toDouble();

      if (currentVault < amountToAllocate) {
        throw Exception("Insufficient savings in vault!");
      }

      transaction.update(userRef, {
        'totalSavings': currentVault - amountToAllocate,
      });

      transaction.update(goalRef, {
        'currentAmount': goal.currentAmount + amountToAllocate,
      });
    });

    // Record contribution history
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('goals')
        .doc(goal.id)
        .collection('contributions')
        .add({
          'amount': amountToAllocate,
          'walletId': null,
          'walletName': 'Savings Vault',
          'date': FieldValue.serverTimestamp(),
        });

    await ActivityLogService.log(
      type: ActivityType.goalAllocated,
      description:
          'Allocated \u20B1${amountToAllocate.toStringAsFixed(2)} to "${goal.title}"',
      metadata: {'goalId': goal.id, 'amount': amountToAllocate},
    );
  }

  /// Streams contribution history for a specific goal.
  Stream<List<Map<String, dynamic>>> getContributions(String goalId) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('goals')
        .doc(goalId)
        .collection('contributions')
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs.map((doc) {
            final data = doc.data();
            data['id'] = doc.id;
            return data;
          }).toList(),
        );
  }

  bool _isPositiveCentAmount(double amount) {
    final cents = amount * 100;
    return amount.isFinite &&
        amount >= 0.01 &&
        (cents - cents.round()).abs() < 0.000001;
  }

  bool _isCompletedGoal(Map<String, dynamic> goalData) {
    final targetValue = goalData['targetAmount'];
    final currentValue = goalData['currentAmount'];
    final targetAmount = targetValue is num ? targetValue.toDouble() : null;
    final currentAmount = currentValue is num ? currentValue.toDouble() : null;
    final completedWalletId = goalData['completedWalletId'];

    return (targetAmount != null &&
            currentAmount != null &&
            targetAmount.isFinite &&
            currentAmount.isFinite &&
            targetAmount > 0 &&
            currentAmount >= targetAmount) ||
        (completedWalletId is String && completedWalletId.trim().isNotEmpty);
  }

  /// Removes a stored incoming contribution from an incomplete goal and refunds
  /// its local source wallet when one was recorded.
  Future<void> removeContribution({
    required String goalId,
    required String contributionId,
  }) async {
    final userRef = _firestore.collection('users').doc(uid);
    final goalRef = userRef.collection('goals').doc(goalId);
    final contributionRef = goalRef
        .collection('contributions')
        .doc(contributionId);

    await _firestore.runTransaction((transaction) async {
      final goalSnapshot = await transaction.get(goalRef);
      final contributionSnapshot = await transaction.get(contributionRef);
      if (!goalSnapshot.exists) {
        throw Exception('Goal not found.');
      }
      if (!contributionSnapshot.exists) {
        throw Exception('Contribution not found.');
      }

      final goalData = goalSnapshot.data()!;
      if (_isCompletedGoal(goalData)) {
        throw StateError('Completed goal contributions cannot be removed.');
      }

      final contributionData = contributionSnapshot.data()!;
      final contributionType = contributionData['type'];
      if (contributionType != null && contributionType != 'contribution') {
        throw ArgumentError('Only incoming goal contributions can be removed.');
      }

      final amountValue = contributionData['amount'];
      final amount = amountValue is num ? amountValue.toDouble() : null;
      final currentValue = goalData['currentAmount'];
      final currentAmount = currentValue is num
          ? currentValue.toDouble()
          : null;
      if (amount == null ||
          !_isPositiveCentAmount(amount) ||
          currentAmount == null ||
          !currentAmount.isFinite ||
          currentAmount < amount) {
        throw ArgumentError('Contribution record is invalid.');
      }

      final storedWalletId = contributionData['walletId'];
      final walletId =
          storedWalletId is String && storedWalletId.trim().isNotEmpty
          ? storedWalletId
          : null;
      DocumentReference<Map<String, dynamic>>? walletRef;
      DocumentSnapshot<Map<String, dynamic>>? walletSnapshot;
      DocumentReference<Map<String, dynamic>>? refundTransactionRef;

      if (walletId != null) {
        walletRef = userRef.collection('wallets').doc(walletId);
        refundTransactionRef = walletRef.collection('transactions').doc();
        walletSnapshot = await transaction.get(walletRef);
        if (!walletSnapshot.exists) {
          throw Exception('Source wallet not found.');
        }

        final walletBalanceValue = walletSnapshot.data()?['balance'];
        final walletBalance = walletBalanceValue is num
            ? walletBalanceValue.toDouble()
            : null;
        final refundedBalance = walletBalance == null
            ? null
            : walletBalance + amount;
        if (walletBalance == null ||
            !walletBalance.isFinite ||
            walletBalance < 0 ||
            refundedBalance == null ||
            !refundedBalance.isFinite ||
            refundedBalance < 0) {
          throw ArgumentError('Source wallet balance is invalid.');
        }
      }

      // Every document read above is complete before any transaction writes.
      transaction.update(goalRef, {'currentAmount': currentAmount - amount});
      transaction.delete(contributionRef);

      if (walletRef != null && walletSnapshot != null) {
        final walletBalance = (walletSnapshot.data()!['balance'] as num)
            .toDouble();
        transaction.update(walletRef, {'balance': walletBalance + amount});
        transaction.set(refundTransactionRef!, {
          'type': WalletTransactionType.income.name,
          'amount': amount,
          'description': 'Refund: goal contribution removed',
          'date': Timestamp.fromDate(DateTime.now()),
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  /// Releases active goal funds into a budget-included debit wallet.
  Future<void> releaseEmergencyFunds({
    required String goalId,
    required String destinationWalletId,
    required double amount,
  }) async {
    if (!_isPositiveCentAmount(amount)) {
      throw ArgumentError('Emergency release must be at least ₱0.01.');
    }
    if (goalId.trim().isEmpty || destinationWalletId.trim().isEmpty) {
      throw ArgumentError('A goal and destination account are required.');
    }

    final userRef = _firestore.collection('users').doc(uid);
    final goalRef = userRef.collection('goals').doc(goalId);
    final destinationWalletRef = userRef
        .collection('wallets')
        .doc(destinationWalletId);
    final destinationTransactionRef = destinationWalletRef
        .collection('transactions')
        .doc();
    final releaseRef = goalRef.collection('contributions').doc();

    await _firestore.runTransaction((transaction) async {
      final goalSnapshot = await transaction.get(goalRef);
      final walletSnapshot = await transaction.get(destinationWalletRef);
      if (!goalSnapshot.exists) {
        throw Exception('Goal not found.');
      }
      if (!walletSnapshot.exists) {
        throw Exception('Destination account not found.');
      }

      final goalData = goalSnapshot.data()!;
      final targetValue = goalData['targetAmount'];
      final currentValue = goalData['currentAmount'];
      final targetAmount = targetValue is num ? targetValue.toDouble() : null;
      final currentAmount = currentValue is num
          ? currentValue.toDouble()
          : null;
      if (targetAmount == null ||
          currentAmount == null ||
          !targetAmount.isFinite ||
          !currentAmount.isFinite ||
          targetAmount <= 0 ||
          currentAmount < 0 ||
          _isCompletedGoal(goalData)) {
        throw StateError(
          'Emergency releases are only available for active goals.',
        );
      }
      if (!_isPositiveCentAmount(amount) || amount > currentAmount) {
        throw ArgumentError('Release amount exceeds available goal funds.');
      }

      final walletData = walletSnapshot.data()!;
      final accountClassification =
          (walletData['accountClassification'] as String? ?? 'debit')
              .toLowerCase()
              .replaceAll(RegExp(r'[\s-]+'), '_');
      final isDebit =
          accountClassification == 'debit' ||
          accountClassification == 'debit_account' ||
          accountClassification == 'debitaccount';
      final walletBalanceValue = walletData['balance'];
      final walletBalance = walletBalanceValue is num
          ? walletBalanceValue.toDouble()
          : null;
      final resultingBalance = walletBalance == null
          ? null
          : walletBalance + amount;
      if (!isDebit ||
          walletData['includeInBudget'] == false ||
          walletBalance == null ||
          !walletBalance.isFinite ||
          walletBalance < 0 ||
          resultingBalance == null ||
          !resultingBalance.isFinite ||
          resultingBalance < 0) {
        throw ArgumentError(
          'Destination must be a budget-included debit account with a valid balance.',
        );
      }

      final newCurrentAmount = currentAmount - amount;
      if (!newCurrentAmount.isFinite || newCurrentAmount < 0) {
        throw ArgumentError('Release would create an invalid goal balance.');
      }

      final destinationWalletName = walletData['name'] as String?;
      if (destinationWalletName == null ||
          destinationWalletName.trim().isEmpty) {
        throw ArgumentError('Destination account is invalid.');
      }

      // Every document read above is complete before any transaction writes.
      transaction.update(goalRef, {'currentAmount': newCurrentAmount});
      transaction.update(destinationWalletRef, {'balance': resultingBalance});
      transaction.set(destinationTransactionRef, {
        'type': WalletTransactionType.income.name,
        'operationType': 'goalEmergencyRelease',
        'amount': amount,
        'description': 'Emergency release from goal',
        'date': Timestamp.fromDate(DateTime.now()),
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.set(releaseRef, {
        'type': 'emergency_release',
        'amount': amount,
        'destinationWalletId': destinationWalletId,
        'destinationWalletName': destinationWalletName,
        'date': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Deletes a goal and handles funds correctly.
  ///
  /// If the goal had a completion wallet created, that wallet is deleted first
  /// to avoid double-counting. Contributions are then refunded to their source
  /// wallets. Emergency release contributions are skipped since that money was
  /// already returned at release time.
  Future<void> deleteGoal(String goalId) async {
    final goalRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('goals')
        .doc(goalId);

    final goalSnap = await goalRef.get();
    final goalData = goalSnap.data() ?? {};
    final completedWalletId = goalData['completedWalletId'] as String?;
    final isCompleted =
        completedWalletId != null && completedWalletId.isNotEmpty;

    final contributions = await goalRef.collection('contributions').get();

    final batch = _firestore.batch();

    // Delete the completion wallet (and its transactions) if it exists.
    // This prevents double-counting when contributions are refunded below.
    if (isCompleted) {
      final completedWalletRef = _firestore
          .collection('users')
          .doc(uid)
          .collection('wallets')
          .doc(completedWalletId);
      final completedWalletSnap = await completedWalletRef.get();
      if (completedWalletSnap.exists) {
        final walletTxSnap =
            await completedWalletRef.collection('transactions').get();
        for (final tx in walletTxSnap.docs) {
          batch.delete(tx.reference);
        }
        batch.delete(completedWalletRef);
      }
    }

    // Refund every contribution back to its source wallet.
    for (final doc in contributions.docs) {
      final data = doc.data();
      final amount = (data['amount'] as num?)?.toDouble() ?? 0.0;
      final walletId = data['walletId'] as String?;
      final type = data['type'] as String?;

      // Skip emergency_release entries — already returned to a wallet at release time.
      if (type == 'emergency_release') {
        batch.delete(doc.reference);
        continue;
      }

      if (walletId != null && amount > 0) {
        final walletRef = _firestore
            .collection('users')
            .doc(uid)
            .collection('wallets')
            .doc(walletId);

        batch.update(walletRef, {'balance': FieldValue.increment(amount)});

        final txRef = walletRef.collection('transactions').doc();
        batch.set(txRef, {
          'type': 'income',
          'amount': amount,
          'description': 'Refund: goal deleted',
          'date': Timestamp.fromDate(DateTime.now()),
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      batch.delete(doc.reference);
    }

    // Delete the goal itself
    batch.delete(goalRef);

    await batch.commit();
  }
}

final goalServiceProvider = Provider<GoalService?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  return GoalService(user.uid);
});

final goalsStreamProvider = StreamProvider<List<GoalModel>>((ref) {
  final service = ref.watch(goalServiceProvider);
  return service != null ? service.getGoals() : Stream.value([]);
});

/// Watches a single goal by id, derived from the existing goals stream.
/// The detail screen uses this so it stays live after mutations (e.g. emergency release).
final goalByIdProvider = Provider.family<GoalModel?, String>((ref, goalId) {
  final goals = ref.watch(goalsStreamProvider).value ?? [];
  try {
    return goals.firstWhere((g) => g.id == goalId);
  } catch (_) {
    return null;
  }
});

final vaultBalanceProvider = StreamProvider<double>((ref) {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return Stream.value(0.0);

  return FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
      .snapshots()
      .map((snapshot) {
        final data = snapshot.data();
        return (data?['totalSavings'] ?? 0.0).toDouble();
      });
});
