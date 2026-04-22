import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/views/onboarding/onboarding_screen.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';

class ProfileService {
  /// Permanently deletes the user's account and all associated data.
  /// Requires re-authentication for security before deletion.
  Future<void> deleteAccount(
    BuildContext context,
    WidgetRef ref, {
    String? password,
  }) async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) return;

    final uid = firebaseUser.uid;
    final db = FirebaseFirestore.instance;

    try {
      // Re-authenticate before deletion (required by Firebase)
      final providers = firebaseUser.providerData
          .map((p) => p.providerId)
          .toList();

      if (providers.contains('google.com')) {
        // Re-auth via Google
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

      // Delete all subcollections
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

      // Delete user document
      batch.delete(db.collection('users').doc(uid));
      await batch.commit();

      // Delete Firebase Auth account
      await firebaseUser.delete();

      // Sign out Google if applicable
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
        final msg = e.code == 'wrong-password'
            ? "Incorrect password. Please try again."
            : e.code == 'requires-recent-login'
            ? "Please log out and log back in before deleting your account."
            : "Deletion failed: ${e.message}";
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
