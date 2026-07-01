import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/views/onboarding/onboarding_screen.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';

class ProfileService {
  /// Schedules account deletion 30 days from now.
  /// Requires re-authentication before scheduling.
  /// The actual deletion is handled by a Cloud Function that checks
  /// scheduledDeletionDate daily.
  Future<void> scheduleAccountDeletion(
    BuildContext context,
    WidgetRef ref, {
    String? password,
  }) async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) return;

    final uid = firebaseUser.uid;
    final db = FirebaseFirestore.instance;

    try {
      // Re-authenticate before scheduling (required by Firebase for sensitive ops)
      final providers = firebaseUser.providerData
          .map((p) => p.providerId)
          .toList();

      if (providers.contains('google.com')) {
        final googleUser = await GoogleSignIn.instance.authenticate();
        final googleAuth = googleUser.authentication;
        final credential = GoogleAuthProvider.credential(
          idToken: googleAuth.idToken,
        );
        await firebaseUser.reauthenticateWithCredential(credential);
      } else if (providers.contains('password') && password != null) {
        final credential = EmailAuthProvider.credential(
          email: firebaseUser.email!,
          password: password,
        );
        await firebaseUser.reauthenticateWithCredential(credential);
      }

      final deletionDate = DateTime.now().add(const Duration(days: 30));

      await db.collection('users').doc(uid).update({
        'scheduledDeletionDate': Timestamp.fromDate(deletionDate),
      });

      if (context.mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          title: "Deletion Scheduled",
          message:
              "Your account will be deleted on ${_formatDate(deletionDate)}. You can cancel this anytime before then.",
        );
      }
    } on FirebaseAuthException catch (e) {
      if (context.mounted) {
        final msg = e.code == 'wrong-password'
            ? "Incorrect password. Please try again."
            : e.code == 'requires-recent-login'
            ? "Please log out and log back in, then try again."
            : "Failed: ${e.message}";
        WidgetSnackbar.showError(context: context, message: msg);
      }
    } catch (e) {
      if (context.mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: "Something went wrong. Please try again.",
        );
      }
    }
  }

  /// Cancels a previously scheduled account deletion.
  Future<void> cancelAccountDeletion(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'scheduledDeletionDate': FieldValue.delete(),
      });

      if (context.mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          title: "Deletion Cancelled",
          message: "Your account deletion has been cancelled. Welcome back!",
        );
      }
    } catch (e) {
      if (context.mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: "Could not cancel deletion. Please try again.",
        );
      }
    }
  }

  /// Immediately deletes the account — called by the Cloud Function after
  /// the 30-day window, or if the user wants to delete right away after
  /// the scheduled date has passed.
  Future<void> executeAccountDeletion(BuildContext context) async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) return;

    final uid = firebaseUser.uid;
    final db = FirebaseFirestore.instance;
    final providers = firebaseUser.providerData
        .map((p) => p.providerId)
        .toList();

    try {
      final batch = db.batch();
      final collections = [
        'envelopes',
        'bills',
        'transactions',
        'goals',
        'chatHistory',
        'activityLog',
        'paymentHistory',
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

      batch.delete(db.collection('users').doc(uid));
      await batch.commit();

      await firebaseUser.delete();

      if (providers.contains('google.com')) {
        await GoogleSignIn.instance.signOut();
      }

      if (context.mounted) {
        context.pushAndClear(const OnboardingScreen());
        WidgetSnackbar.showSuccess(
          context: context,
          title: "Account Deleted",
          message: "Your account and all data have been permanently removed.",
        );
      }
    } on FirebaseAuthException catch (e) {
      if (context.mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: e.code == 'requires-recent-login'
              ? "Please log out and log back in before deleting your account."
              : "Deletion failed: ${e.message}",
        );
      }
    } catch (e) {
      if (context.mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: "Something went wrong. Please try again.",
        );
      }
    }
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  /// Updates profile fields for the given user.
  /// Only provided (non-null) fields are validated and persisted.
  /// Throws [ArgumentError] if validation fails for any field.
  /// Throws on Firestore network errors (not caught internally).
  Future<void> updateProfile({
    required String uid,
    String? username,
    String? phoneNumber,
  }) async {
    final Map<String, dynamic> updates = {};

    // Validate and collect username if provided
    if (username != null) {
      final trimmed = username.trim();
      if (trimmed.length < 2 || trimmed.length > 30) {
        throw ArgumentError(
          'Username must be between 2 and 30 characters.',
        );
      }
      updates['username'] = trimmed;
    }

    // Validate and collect phone number if provided
    if (phoneNumber != null) {
      final trimmed = phoneNumber.trim();
      if (trimmed.isNotEmpty) {
        final phoneRegex = RegExp(r'^(09\d{9}|\+63\d{10})$');
        if (!phoneRegex.hasMatch(trimmed)) {
          throw ArgumentError(
            'Phone number must be a valid PH mobile number (e.g. 09123456789 or +639123456789).',
          );
        }
      }
      updates['phoneNumber'] = trimmed;
    }

    // Only write to Firestore if there are fields to update
    if (updates.isNotEmpty) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .update(updates);
    }
  }

  Future<void> resetUserProgress(BuildContext context, WidgetRef ref) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final db = FirebaseFirestore.instance;

    try {
      // Delete wallet transactions sub-collections first
      final walletDocs = await db
          .collection('users')
          .doc(uid)
          .collection('wallets')
          .get();
      for (var walletDoc in walletDocs.docs) {
        final txSnap = await walletDoc.reference.collection('transactions').get();
        for (var tx in txSnap.docs) {
          await tx.reference.delete();
        }
      }

      // Delete goal contributions sub-collections
      final goalDocs = await db
          .collection('users')
          .doc(uid)
          .collection('goals')
          .get();
      for (var goalDoc in goalDocs.docs) {
        final contribSnap = await goalDoc.reference.collection('contributions').get();
        for (var contrib in contribSnap.docs) {
          await contrib.reference.delete();
        }
      }

      // Delete top-level collections
      final collections = [
        'envelopes',
        'bills',
        'transactions',
        'goals',
        'wallets',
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
          await doc.reference.delete();
        }
      }

      // Reset user-level fields
      await db.collection('users').doc(uid).update({
        'monthlyIncome': 0.0,
        'totalSavings': 0.0,
      });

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
