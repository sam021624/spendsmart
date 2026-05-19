import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

enum ActivityType {
  envelopeCreated,
  envelopeDeleted,
  budgetAdjusted,
  expenseLogged,
  billPaid,
  incomeDeposited,
  goalCreated,
  goalAllocated,
  savingsDeposited,
  categoryChanged,
  walletCreated,
  walletDeleted,
  walletTransfer,
}

class ActivityLogService {
  static Future<void> log({
    required ActivityType type,
    required String description,
    Map<String, dynamic>? metadata,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('activityLog')
        .add({
          'type': type.name,
          'description': description,
          'metadata': metadata ?? {},
          'createdAt': FieldValue.serverTimestamp(),
        });
  }
}
