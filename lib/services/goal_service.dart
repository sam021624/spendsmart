import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/services/activity_log_service.dart';
import '../models/goal_model.dart';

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
      colorValue: color.value,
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
      colorValue: color.value,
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
        .map((snap) => snap.docs.map((doc) {
              final data = doc.data();
              data['id'] = doc.id;
              return data;
            }).toList());
  }

  /// Deletes a goal and all its contribution records.
  Future<void> deleteGoal(String goalId) async {
    final goalRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('goals')
        .doc(goalId);

    // Delete contributions sub-collection
    final contributions = await goalRef.collection('contributions').get();
    for (final doc in contributions.docs) {
      await doc.reference.delete();
    }

    // Delete the goal itself
    await goalRef.delete();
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
