import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/providers/auth_provider.dart';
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
    required String deadline,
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
  }

  Future<void> updateGoal({
    required String goalId,
    required String title,
    required double targetAmount,
    required String deadline,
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
      await _firestore.collection('users').doc(uid).set({
        'totalSavings': FieldValue.increment(amount),
      }, SetOptions(merge: true));

      print("Vault Updated: +$amount");
    } catch (e) {
      print("Error updating vault: $e");
    }
  }

  Future<void> allocateToGoal(GoalModel goal, double amountToAllocate) async {
    final userRef = _firestore.collection('users').doc(uid);
    final goalRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('goals')
        .doc(goal.id);

    return _firestore.runTransaction((transaction) async {
      final userSnap = await transaction.get(userRef);
      double currentGlobal = (userSnap.data()?['totalSavings'] ?? 0.0)
          .toDouble();

      if (currentGlobal < amountToAllocate) {
        throw Exception("Insufficient savings in vault!");
      }

      transaction.update(userRef, {
        'totalSavings': currentGlobal - amountToAllocate,
      });

      transaction.update(goalRef, {
        'currentAmount': goal.currentAmount + amountToAllocate,
      });
    });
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
