import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';

class ProfileService {
  Future<void> resetUserProgress(BuildContext context, WidgetRef ref) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final db = FirebaseFirestore.instance;
    final batch = db.batch();

    try {
      final collections = [
        'envelopes',
        'bills',
        'transactions',
        'goals',
        'chatHistory',
        'activityLog',
      ];

      for (var coll in collections) {
        final snapshots = await db
            .collection('users')
            .doc(uid)
            .collection(coll)
            .get();
        for (var doc in snapshots.docs) {
          batch.delete(doc.reference);
        }
      }

      batch.update(db.collection('users').doc(uid), {
        'monthlyIncome': 0.0,
        'totalSavings': 0.0,
      });

      await batch.commit();

      if (context.mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          title: "Progress Reset",
          message: "Your data has been cleared. Start fresh!",
        );
      }
    } catch (e) {
      if (context.mounted) {
        WidgetSnackbar.showError(context: context, message: "Reset failed: $e");
      }
    }
  }
}
