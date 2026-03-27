import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/models/bill_model.dart';

final authStateProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

class BillService {
  BillService(this.uid);

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String uid;

  Future<void> addBill({
    required String name,
    required double amount,
    required DateTime dueDate,
    required String envelopeId,
  }) async {
    final docRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('bills')
        .doc();

    await docRef.set({
      'id': docRef.id,
      'envelopeId': envelopeId,
      'name': name,
      'amount': amount,
      'paidAmount': 0.0,
      'dueDate': dueDate.toIso8601String(),
      'isPaid': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteBill({
    required String billId,
    required String envelopeId,
    required double amount,
    required bool isPaid,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final batch = _firestore.batch();
    final userDoc = _firestore.collection('users').doc(user.uid);

    final billRef = userDoc.collection('bills').doc(billId);
    batch.delete(billRef);

    if (isPaid) {
      final envelopeRef = userDoc.collection('envelopes').doc(envelopeId);
      batch.update(envelopeRef, {
        'remainingAmount': FieldValue.increment(amount),
      });

      final txQuery = await userDoc
          .collection('transactions')
          .where('billId', isEqualTo: billId)
          .get();

      for (var doc in txQuery.docs) {
        batch.delete(doc.reference);
      }
    }

    await batch.commit();
  }

  Future<void> payBill({required BillModel bill, double? actualAmount}) async {
    // Use the provided actualAmount, otherwise fallback to the estimated bill.amount
    final finalPaidAmount = actualAmount ?? bill.amount;

    final billRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('bills')
        .doc(bill.id);
    final envRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('envelopes')
        .doc(bill.envelopeId);
    final txRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('transactions')
        .doc();

    return _firestore.runTransaction((transaction) async {
      final envSnap = await transaction.get(envRef);
      if (!envSnap.exists) throw Exception("Source envelope not found!");

      double currentRemaining = (envSnap.data()?['remainingAmount'] ?? 0.0)
          .toDouble();

      transaction.update(billRef, {
        'isPaid': true,
        'amount': finalPaidAmount,
        'paidAmount': finalPaidAmount,
      });

      transaction.update(envRef, {
        'remainingAmount': currentRemaining - finalPaidAmount,
      });

      transaction.set(txRef, {
        'id': txRef.id,
        'envelopeId': bill.envelopeId,
        'amount': finalPaidAmount,
        'productName': "Paid Bill: ${bill.name}",
        'timestamp': FieldValue.serverTimestamp(),
        'type': 'bill_payment',
      });
    });
  }

  Future<void> updateBill({
    required String billId,
    required String name,
    required double amount,
    required DateTime dueDate,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('bills')
          .doc(billId)
          .update({
            'name': name,
            'amount': amount,
            'dueDate': Timestamp.fromDate(dueDate),
          });
    } catch (e) {
      debugPrint("Update Error: $e");
    }
  }
}
