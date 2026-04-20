import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/services/activity_log_service.dart';
import '../models/envelope_model.dart';

final authStateProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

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
            return EnvelopeModel.fromMap(doc.data());
          }).toList();
        });
  }

  String _decideCategoryWithAI(String name) {
    final needsKeywords = [
      'rent',
      'food',
      'electricity',
      'water',
      'bill',
      'grocery',
      'medicine',
      'internet',
      'tax',
      'insurance',
      'gas',
      'transport',
    ];

    String input = name.toLowerCase();
    for (var keyword in needsKeywords) {
      if (input.contains(keyword)) return "Needs";
    }
    return "Wants";
  }

  Future<void> addEnvelope({
    required String name,
    required double amount,
    required String type,
    required String category,
    DateTime? dueDate,
  }) async {
    String finalCategory = category;
    if (category == "AI") {
      finalCategory = _decideCategoryWithAI(name);
    }

    final docRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .doc();

    await docRef.set({
      'id': docRef.id,
      'name': name,
      'budgetAmount': amount,
      'remainingAmount': amount,
      'type': type,
      'category': finalCategory,
      'dueDate': dueDate?.toIso8601String(),
      'createdAt': FieldValue.serverTimestamp(),
    });

    await ActivityLogService.log(
      type: ActivityType.envelopeCreated,
      description: 'Created envelope "$name" ($finalCategory)',
      metadata: {'envelopeId': docRef.id, 'amount': amount},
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

  Future<void> deleteEnvelope(String id) async {
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('envelopes')
          .doc(id)
          .delete();
      await ActivityLogService.log(
        type: ActivityType.envelopeDeleted,
        description: 'Deleted an envelope',
        metadata: {'envelopeId': id},
      );
    } catch (e) {
      debugPrint("Error deleting envelope: $e");
      rethrow;
    }
  }

  Future<void> addTransaction({
    required String envelopeId,
    required double amount,
    required String productName,
    bool isBill = false,
    String? billId,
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
        'timestamp': FieldValue.serverTimestamp(),
      });
    });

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
