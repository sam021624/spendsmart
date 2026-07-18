import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:spendsmart/models/wallet_model.dart';

// ---------------------------------------------------------------------------
// OnboardingStepState
// ---------------------------------------------------------------------------

class OnboardingStepState {
  final int currentStep;
  final int totalSteps;
  final bool isCompleting;
  final bool isCompleted;
  final String? error;

  const OnboardingStepState({
    this.currentStep = 0,
    this.totalSteps = 3,
    this.isCompleting = false,
    this.isCompleted = false,
    this.error,
  });

  OnboardingStepState copyWith({
    int? currentStep,
    int? totalSteps,
    bool? isCompleting,
    bool? isCompleted,
    String? error,
    bool clearError = false,
  }) =>
      OnboardingStepState(
        currentStep: currentStep ?? this.currentStep,
        totalSteps: totalSteps ?? this.totalSteps,
        isCompleting: isCompleting ?? this.isCompleting,
        isCompleted: isCompleted ?? this.isCompleted,
        error: clearError ? null : (error ?? this.error),
      );
}

// ---------------------------------------------------------------------------
// OnboardingStepNotifier
// ---------------------------------------------------------------------------

class OnboardingStepNotifier extends StateNotifier<OnboardingStepState> {
  final FirebaseFirestore _firestore;

  OnboardingStepNotifier({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        super(const OnboardingStepState());

  /// Advances to the next onboarding step.
  void nextStep() {
    if (state.currentStep < state.totalSteps - 1) {
      state = state.copyWith(
        currentStep: state.currentStep + 1,
        clearError: true,
      );
    }
  }

  /// Returns to the previous onboarding step.
  void previousStep() {
    if (state.currentStep > 0) {
      state = state.copyWith(
        currentStep: state.currentStep - 1,
        clearError: true,
      );
    }
  }

  /// Completes the onboarding flow by persisting wallets, envelopes,
  /// and marking onboarding as completed in a single Firestore batch write.
  ///
  /// [uid] — the authenticated user's ID.
  /// [wallets] — a map of selected wallet types to their starting balances.
  /// [envelopeTemplates] — list of envelope template maps to create.
  ///
  /// On success, sets [isCompleted] to true (signals navigation to Dashboard).
  /// On failure, sets [error] with a message and allows retry.
  Future<void> completeOnboarding(
    String uid,
    Map<WalletType, double> wallets, {
    List<Map<String, dynamic>> envelopeTemplates = const [],
  }) async {
    state = state.copyWith(isCompleting: true, clearError: true);

    try {
      final batch = _firestore.batch();

      // Create wallet documents
      final walletsCollection =
          _firestore.collection('users').doc(uid).collection('wallets');

      for (final entry in wallets.entries) {
        final walletType = entry.key;
        final balance = entry.value;
        final docRef = walletsCollection.doc();

        batch.set(docRef, {
          'type': walletType.name,
          'accountClassification': AccountClassification.debit.name,
          'name': walletType.label,
          'balance': balance,
          'includeInBudget': true,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      // Create envelope documents
      final envelopesCollection =
          _firestore.collection('users').doc(uid).collection('envelopes');

      for (final template in envelopeTemplates) {
        final docRef = envelopesCollection.doc();
        batch.set(docRef, {
          'id': docRef.id,
          'name': template['name'] as String,
          'budgetAmount': 0.0,
          'remainingAmount': 0.0,
          'type': 'spending',
          'category': template['category'] as String? ?? 'Needs',
          'classification': (template['category'] as String? ?? 'needs').toLowerCase() == 'wants' ? 'wants' : 'needs',
          'resetPeriod': 'monthly',
          'isPaid': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      // Mark onboarding as completed on the user document
      final userDocRef = _firestore.collection('users').doc(uid);
      batch.update(userDocRef, {'onboardingCompleted': true});

      await batch.commit();

      state = state.copyWith(isCompleting: false, isCompleted: true);
    } catch (e) {
      state = state.copyWith(
        isCompleting: false,
        error: 'Failed to complete onboarding. Please try again.',
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Provider
// ---------------------------------------------------------------------------

final onboardingStepProvider =
    StateNotifierProvider.autoDispose<OnboardingStepNotifier, OnboardingStepState>(
  (ref) => OnboardingStepNotifier(),
);
